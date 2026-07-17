#!/usr/bin/env python3
"""Run the mirror motion simulation from user-supplied YAML files.

Example:
    python3 run_sim.py --plan configs/plan_100deg_20fps.yaml \
        --physical configs/physical_100deg.yaml --plot
"""

import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from mirror_sim import (ConfigError, compute_stats, load_physical, load_plan,
                        print_human, run_simulation, to_json, write_log)


def main():
    parser = argparse.ArgumentParser(
        description="Simulate the mirror motion controller against the "
        "plant model, both built from YAML files.")
    parser.add_argument("--plan", required=True,
                        help="plan YAML (trajectory parameters and gains)")
    parser.add_argument("--physical", required=True,
                        help="physical YAML (plant model of the hardware)")
    parser.add_argument("--duration", type=float, default=4.0,
                        help="simulated time in s (0.5 .. 30, default 4)")
    parser.add_argument("--out", default="out",
                        help="output directory (default ./out)")
    parser.add_argument("--log", default=None,
                        help="trajectory TSV path (default "
                        "<out>/log-<plan>-<physical>.tsv)")
    parser.add_argument("--json", action="store_true",
                        help="print the statistics as JSON")
    parser.add_argument("--plot", action="store_true",
                        help="also write PNG plots next to the log")
    args = parser.parse_args()

    if not 0.5 <= args.duration <= 30.0:
        parser.error("duration must be 0.5 .. 30 s")

    try:
        plan_spec = load_plan(args.plan)
        plant = load_physical(args.physical)
    except ConfigError as e:
        print("error: %s" % e, file=sys.stderr)
        return 2

    result = run_simulation(plan_spec.entirety, plant, args.duration)
    if result.error:
        print("controller reported an error at t = %.5f s" %
              result.error_time_s, file=sys.stderr)

    name = "%s-%s" % (plan_spec.name, plant.name) if plant.name \
        else plan_spec.name
    os.makedirs(args.out, exist_ok=True)
    log_path = args.log or os.path.join(args.out, "log-%s.tsv" % name)
    write_log(log_path, result)

    stats = compute_stats(result, plant.bumper_asymptote,
                          plan_spec.center_speed_rad_s)
    if args.json:
        print(to_json(name, stats, args.duration, plan_spec.center_speed_rad_s,
                      plan_spec.frame_duration_ms, result.error, log_path))
    else:
        print_human(name, stats, plan_spec.center_speed_rad_s,
                    plan_spec.frame_duration_ms, error=result.error)
        print("log written to %s" % log_path)

    if args.plot:
        from mirror_sim.plotting import plot_run
        for path in plot_run(result, plan_spec, plant, args.out, name):
            print("plot written to %s" % path)

    return 1 if result.error else 0


if __name__ == "__main__":
    sys.exit(main())
