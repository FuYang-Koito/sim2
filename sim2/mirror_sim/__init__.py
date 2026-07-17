"""Data-driven mirror motion simulation.

The user supplies a plan YAML (trajectory parameters, as in plan.c) and a
physical YAML (plant model of the hardware); this package builds the
firmware-faithful controller and the plant from them and runs the closed
loop.
"""

from .config import ConfigError, load_physical, load_plan
from .simulate import read_log, run_simulation, write_log
from .stats import compute_stats, print_human, to_json

__all__ = [
    "ConfigError", "load_physical", "load_plan", "read_log",
    "run_simulation", "write_log", "compute_stats", "print_human", "to_json",
]
