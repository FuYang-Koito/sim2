#!/usr/bin/env python3
"""Local web UI for the mirror motion simulation.

Serves web/index.html and a small JSON API on localhost; the simulation runs
in-process from the YAML texts the page sends, so nothing ever leaves the
machine.  Standard library only.

    python3 server.py            # http://127.0.0.1:8000/ and open a browser
    python3 server.py --port 9000 --no-open
"""

import argparse
import json
import os
import re
import sys
import tempfile
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from mirror_sim import (ConfigError, compute_stats, load_physical, load_plan,
                        run_simulation, write_log)
from mirror_sim.firmware import ENCODER_RESOLUTION_COUNT_DEG, TIME_UNIT_S
from mirror_sim.plant import degrees_from_angle
from mirror_sim.stats import to_record

HERE = os.path.dirname(os.path.abspath(__file__))
WEB_DIR = os.path.join(HERE, "web")
OUT_DIR = os.path.join(HERE, "out")
CONFIG_DIR = os.path.join(HERE, "configs")

# Points sent to the browser: min/max envelope buckets for the whole run and
# a stride cap for the steady-state zoom.
OVERVIEW_BUCKETS = 1200
ZOOM_MAX_POINTS = 4000


def _load_yaml_text(loader, text, kind):
    """Run one of the config loaders on YAML given as a string."""
    if not isinstance(text, str) or not text.strip():
        raise ConfigError("the %s YAML is empty" % kind)
    handle = tempfile.NamedTemporaryFile("w", suffix=".yaml",
                                         prefix=kind + "-", delete=False)
    try:
        handle.write(text)
        handle.close()
        return loader(handle.name)
    except ConfigError as e:
        # The loader reports the temp file path; show the input's role
        # instead.
        raise ConfigError(str(e).replace(handle.name,
                                         "%s YAML" % kind)) from e
    finally:
        os.unlink(handle.name)


def _rounded(values, digits=6):
    return [round(float(v), digits) for v in values]


def _envelope(t, y, buckets):
    if len(y) <= buckets:
        return t, y, y
    starts = np.linspace(0, len(y), buckets + 1).astype(np.int64)[:-1]
    return t[starts], np.minimum.reduceat(y, starts), \
        np.maximum.reduceat(y, starts)


def _plan_summary(spec):
    """Human units for a built plan: ms, degrees, degrees per second."""
    entirety = spec.entirety
    to_ms = TIME_UNIT_S * 1.0e3
    to_deg = 1.0 / ENCODER_RESOLUTION_COUNT_DEG
    to_deg_s = to_deg / TIME_UNIT_S
    total_ms = entirety.total_duration * to_ms
    return {
        "name": spec.name,
        "total_duration_ms": round(total_ms, 3),
        "implied_fps": round(1.0e3 / total_ms, 3),
        "start_position_deg": round(entirety.start_position * to_deg, 3),
        "endpoints": [{
            "time_ms": round(p.time * to_ms, 3),
            "position_deg": round(p.position * to_deg, 3),
            "speed_deg_s": round(p.speed * to_deg_s, 1),
            "final": p.final,
        } for p in entirety.endpoints],
    }


def _simulate(payload):
    duration_s = float(payload.get("duration_s", 4.0))
    if not 0.5 <= duration_s <= 30.0:
        raise ConfigError("duration must be 0.5 .. 30 s")
    spec = _load_yaml_text(load_plan, payload.get("plan_yaml"), "plan")
    plant = _load_yaml_text(load_physical, payload.get("physical_yaml"),
                            "physical")

    result = run_simulation(spec.entirety, plant, duration_s)
    stats = compute_stats(result, plant.bumper_asymptote,
                          spec.center_speed_rad_s)

    name = "%s-%s" % (spec.name, plant.name) if plant.name else spec.name
    safe_name = re.sub(r"[^A-Za-z0-9._-]", "_", name)
    os.makedirs(OUT_DIR, exist_ok=True)
    log_name = "web-%d-%s.tsv" % (int(time.time()), safe_name)
    write_log(os.path.join(OUT_DIR, log_name), result)

    record = to_record(name, stats, duration_s, spec.center_speed_rad_s,
                       spec.frame_duration_ms, result.error,
                       "/out/" + log_name)
    record["error_time_s"] = result.error_time_s

    position_deg = degrees_from_angle(result.position_rad)
    t_env, pos_min, pos_max = _envelope(result.time_s, position_deg,
                                        OVERVIEW_BUCKETS)
    record["overview"] = {
        "t": _rounded(t_env),
        "position_min_deg": _rounded(pos_min, 4),
        "position_max_deg": _rounded(pos_max, 4),
    }

    window_s = 5.0e-3 * spec.frame_duration_ms \
        if spec.frame_duration_ms else 0.25
    keep = np.nonzero(result.time_s >=
                      max(0.0, result.time_s[-1] - window_s))[0]
    keep = keep[::max(1, len(keep) // ZOOM_MAX_POINTS)]
    record["zoom"] = {
        "t": _rounded(result.time_s[keep]),
        "position_deg": _rounded(position_deg[keep], 4),
        "position_command_deg":
            _rounded(degrees_from_angle(result.position_command_rad[keep]),
                     4),
        "speed_rad_s": _rounded(result.speed_rad_s[keep], 4),
        "speed_command_rad_s": _rounded(result.speed_command_rad_s[keep], 4),
        "voltage_v": _rounded(result.voltage_v[keep], 4),
    }
    return record


def _clear_cache():
    """Delete the run artifacts (trajectory TSVs) in out/."""
    deleted = 0
    freed_bytes = 0
    if os.path.isdir(OUT_DIR):
        for name in os.listdir(OUT_DIR):
            path = os.path.join(OUT_DIR, name)
            if os.path.isfile(path):
                freed_bytes += os.path.getsize(path)
                os.unlink(path)
                deleted += 1
    return {"deleted": deleted, "freed_bytes": freed_bytes}


def _examples():
    plans, physicals = [], []
    for file_name in sorted(os.listdir(CONFIG_DIR)):
        if not file_name.endswith(".yaml"):
            continue
        with open(os.path.join(CONFIG_DIR, file_name)) as f:
            entry = {"file": file_name, "content": f.read()}
        if file_name.startswith("plan_"):
            plans.append(entry)
        elif file_name.startswith("physical_"):
            physicals.append(entry)
    return {"plans": plans, "physicals": physicals}


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, content_type, body):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_json(self, code, obj):
        self._send(code, "application/json; charset=utf-8",
                   json.dumps(obj).encode())

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/" or path == "/index.html":
            with open(os.path.join(WEB_DIR, "index.html"), "rb") as f:
                self._send(200, "text/html; charset=utf-8", f.read())
        elif path == "/docs" or path == "/docs.html":
            with open(os.path.join(WEB_DIR, "docs.html"), "rb") as f:
                self._send(200, "text/html; charset=utf-8", f.read())
        elif path == "/api/examples":
            self._send_json(200, _examples())
        elif path.startswith("/out/"):
            file_path = os.path.realpath(
                os.path.join(OUT_DIR, os.path.basename(path)))
            if file_path.startswith(os.path.realpath(OUT_DIR) + os.sep) and \
                    os.path.isfile(file_path):
                with open(file_path, "rb") as f:
                    self._send(200, "text/tab-separated-values; charset=utf-8",
                               f.read())
            else:
                self._send_json(404, {"error": "not found"})
        else:
            self._send_json(404, {"error": "not found"})

    def do_POST(self):
        path = urlparse(self.path).path
        try:
            length = int(self.headers.get("Content-Length", "0"))
            payload = json.loads(self.rfile.read(length) or b"{}")
        except (ValueError, json.JSONDecodeError):
            self._send_json(400, {"error": "invalid JSON body"})
            return
        try:
            if path == "/api/simulate":
                self._send_json(200, _simulate(payload))
            elif path == "/api/clear_cache":
                self._send_json(200, _clear_cache())
            elif path == "/api/build":
                spec = _load_yaml_text(load_plan, payload.get("plan_yaml"),
                                       "plan")
                self._send_json(200, _plan_summary(spec))
            else:
                self._send_json(404, {"error": "not found"})
        except (ConfigError, ValueError) as e:
            self._send_json(400, {"error": str(e)})

    def log_message(self, format, *args):
        sys.stderr.write("[%s] %s\n" %
                         (self.log_date_time_string(), format % args))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--no-open", action="store_true",
                        help="do not open a browser")
    args = parser.parse_args()

    server = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = "http://127.0.0.1:%d/" % args.port
    print("mirror motion simulation UI: %s  (Ctrl-C to stop)" % url)
    if not args.no_open:
        threading.Timer(0.3, webbrowser.open, (url,)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
