#!/usr/bin/env python3
"""Validate the Python port against the C++ reference simulation.

For every firmware profile this builds and runs the C++ simulation in
../sim (which links the real firmware sources), runs the Python simulation
from the matching YAML configs, and requires the two trajectory logs to be
bit-identical at the logged precision (%.9g on every column of every row).
"""

import argparse
import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from mirror_sim import load_physical, load_plan, run_simulation, write_log

# (firmware profile, plan YAML, physical YAML) — the profile decides which
# hardware defaults the C++ simulation uses, so the pairing must match.
CASES = [
    (1, "plan_100deg_20fps.yaml", "physical_100deg.yaml"),
    (2, "plan_100deg_10fps_slow_center.yaml", "physical_100deg.yaml"),
    (3, "plan_100deg_10fps.yaml", "physical_100deg.yaml"),
    (4, "plan_120deg_20fps.yaml", "physical_120deg.yaml"),
    (5, "plan_120deg_10fps.yaml", "physical_120deg.yaml"),
    (6, "plan_120deg_10fps_slow_center.yaml", "physical_120deg.yaml"),
]
DURATION_S = 4.0


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    parser = argparse.ArgumentParser(
        description="Compare the Python simulation to the C++ reference.")
    parser.add_argument("--sim-dir", default=os.path.join(here, "..", "sim"),
                        help="directory of the C++ reference simulation")
    parser.add_argument("--out", default=os.path.join(here, "build",
                                                      "validate"),
                        help="where to put the logs being compared")
    args = parser.parse_args()

    if not os.path.isfile(os.path.join(args.sim_dir, "Makefile")):
        print("error: C++ reference simulation not found at %s\n"
              "validate.py needs the full repository checkout (sim/ links "
              "the real firmware sources under zu5ev_spad/).  When sim2 is "
              "used standalone, point --sim-dir at a checkout's sim/ "
              "directory; everything else in sim2 works without it." %
              os.path.abspath(args.sim_dir))
        return 2

    os.makedirs(args.out, exist_ok=True)
    print("building the C++ reference simulation ...")
    subprocess.run(["make", "-C", args.sim_dir], check=True,
                   stdout=subprocess.DEVNULL)
    sim_motion = os.path.join(args.sim_dir, "sim_motion")

    all_identical = True
    for profile, plan_file, physical_file in CASES:
        c_log = os.path.join(args.out, "c-profile%d.tsv" % profile)
        py_log = os.path.join(args.out, "py-profile%d.tsv" % profile)

        subprocess.run([sim_motion, "--profile", str(profile), "--json",
                        "--log", c_log, args.out], check=True,
                       stdout=subprocess.DEVNULL)

        plan_spec = load_plan(os.path.join(here, "configs", plan_file))
        plant = load_physical(os.path.join(here, "configs", physical_file))
        result = run_simulation(plan_spec.entirety, plant, DURATION_S)
        write_log(py_log, result)

        c_data = np.loadtxt(c_log)
        py_data = np.loadtxt(py_log)
        identical = c_data.shape == py_data.shape and \
            bool(np.array_equal(c_data, py_data))
        all_identical &= identical
        if identical:
            print("profile %d (%-28s): OK, %d rows bit-identical" %
                  (profile, plan_spec.name, len(c_data)))
        else:
            print("profile %d (%-28s): MISMATCH" % (profile, plan_spec.name))
            if c_data.shape != py_data.shape:
                print("  shapes: C %s vs Python %s" %
                      (c_data.shape, py_data.shape))
            else:
                difference = np.abs(c_data - py_data)
                row, column = np.unravel_index(np.argmax(difference),
                                               difference.shape)
                print("  max |difference| %.3e at row %d column %d" %
                      (difference.max(), row, column))

    print("PASS: the Python port reproduces the firmware bit for bit"
          if all_identical else "FAIL")
    return 0 if all_identical else 1


if __name__ == "__main__":
    sys.exit(main())
