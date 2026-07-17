"""The closed-loop runner: firmware controller port against the plant model.

Mirrors plant_t::run_simulation in sim/test_motion_compute.cpp, including
the one-iteration latency: the drive computed from the measurements taken at
the start of an iteration is applied at the start of the next iteration.
"""

import numpy as np

from .controller import Controller
from .firmware import DRIVE_INCREMENT_V
from .plant import CONTROLLER_DT, CONTROLLER_STEP_NS, ENCODER_SCALE


class SimulationResult:
    """Per-iteration log of the run, one entry every CONTROLLER_STEP_NS."""

    __slots__ = ("time_s", "position_rad", "speed_rad_s", "current_a",
                 "z_found", "voltage_v", "output_counts",
                 "position_command_rad", "speed_command_rad_s", "error",
                 "error_time_s")

    def half_index(self):
        return len(self.time_s) // 2


def run_simulation(plan_entirety, plant, duration_s):
    iterations = int(round(duration_s * 1.0e9)) // CONTROLLER_STEP_NS

    time_s = np.arange(iterations) * (1.0e-9 * CONTROLLER_STEP_NS)
    position_rad = np.zeros(iterations)
    speed_rad_s = np.zeros(iterations)
    current_a = np.zeros(iterations)
    z_found = np.zeros(iterations, dtype=np.int8)
    voltage_v = np.zeros(iterations)
    output_counts = np.zeros(iterations, dtype=np.int32)
    position_command_rad = np.zeros(iterations)
    speed_command_rad_s = np.zeros(iterations)

    inverse_encoder_scale = 1.0 / ENCODER_SCALE
    speed_command_factor = inverse_encoder_scale / CONTROLLER_DT

    controller = Controller(plan_entirety)
    state = plant.initial_state()
    drive_voltage = 0.0
    target_position = 0
    target_speed = 0.0
    output = 0
    error = False
    error_time_s = None
    logged = iterations

    sensors = plant.sensors
    iterate_controller = controller.iterate
    iterate_plant = plant.iterate
    for i in range(iterations):
        position_rad[i] = state.position
        speed_rad_s[i] = state.speed
        current_a[i] = state.current
        z_found[i] = state.z_found
        voltage_v[i] = drive_voltage
        output_counts[i] = output
        position_command_rad[i] = inverse_encoder_scale * target_position
        speed_command_rad_s[i] = speed_command_factor * float(target_speed)

        control = iterate_controller(sensors(state, i))
        if control.error:
            error = True
            error_time_s = 1.0e-9 * (CONTROLLER_STEP_NS * i)
            logged = i + 1
            break
        target_position = control.target_position
        target_speed = control.target_speed
        output = control.output
        state = iterate_plant(state, drive_voltage)
        drive_voltage = DRIVE_INCREMENT_V * float(output)

    result = SimulationResult()
    result.time_s = time_s[:logged]
    result.position_rad = position_rad[:logged]
    result.speed_rad_s = speed_rad_s[:logged]
    result.current_a = current_a[:logged]
    result.z_found = z_found[:logged]
    result.voltage_v = voltage_v[:logged]
    result.output_counts = output_counts[:logged]
    result.position_command_rad = position_command_rad[:logged]
    result.speed_command_rad_s = speed_command_rad_s[:logged]
    result.error = error
    result.error_time_s = error_time_s
    return result


def write_log(path, result):
    """Write the trajectory TSV in the exact format of the C++ simulation, so
    sim/plot_motion.py and other existing tooling keep working."""
    with open(path, "w") as f:
        f.write("# time_s\tposition_rad\tspeed_rad_s\tcurrent_A\tz_found\t"
                "voltage_V\toutput_counts\tposition_command_rad\t"
                "speed_command_rad_s\n")
        for i in range(len(result.time_s)):
            f.write("%.5f\t%.9g\t%.9g\t%.9g\t%d\t%.9g\t%d\t%.9g\t%.9g\n" % (
                1.0e-9 * (CONTROLLER_STEP_NS * i),
                result.position_rad[i], result.speed_rad_s[i],
                result.current_a[i], int(result.z_found[i]),
                result.voltage_v[i], int(result.output_counts[i]),
                result.position_command_rad[i],
                result.speed_command_rad_s[i]))


def read_log(path):
    """Read a trajectory TSV (either from this simulator or the C++ one) back
    into a SimulationResult."""
    data = np.loadtxt(path)
    result = SimulationResult()
    result.time_s = data[:, 0]
    result.position_rad = data[:, 1]
    result.speed_rad_s = data[:, 2]
    result.current_a = data[:, 3]
    result.z_found = data[:, 4].astype(np.int8)
    result.voltage_v = data[:, 5]
    result.output_counts = data[:, 6].astype(np.int32)
    result.position_command_rad = data[:, 7]
    result.speed_command_rad_s = data[:, 8]
    result.error = False
    result.error_time_s = None
    return result
