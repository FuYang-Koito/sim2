"""Motion statistics, ported from compute_stats in sim/test_motion_compute.cpp.

The statistics are computed over the steady-state part of the run (by
convention the second half, leaving the first half for homing); the peak
angle also covers the entire run including the start.
"""

import json
import math

import numpy as np

from .firmware import OUTPUT_LIMIT
from .plant import (CONTROLLER_DT, CONTROLLER_STEP_NS, angle_from_degrees,
                    degrees_from_angle)


class MotionStats:
    __slots__ = ("fps", "frame_min_ms", "frame_max_ms",
                 "amplitude_negative_deg", "amplitude_positive_deg",
                 "peak_deg", "bumper_deg", "margin_deg", "speed_max_rad_s",
                 "center_error_deg", "power_w", "voltage_max_v",
                 "saturation_percent")


def compute_stats(result, bumper_asymptote_rad, center_speed_rad_s,
                  skip_start=None):
    """`result' is a SimulationResult.  `center_speed_rad_s' is only the
    reference for the center-linearity statistic; pass None to skip it."""
    if skip_start is None:
        skip_start = result.half_index()
    position = result.position_rad
    window_position = position[skip_start:]
    window_speed = result.speed_rad_s[skip_start:]
    window_voltage = result.voltage_v[skip_start:]
    window_current = result.current_a[skip_start:]
    window_output = result.output_counts[skip_start:]

    stats = MotionStats()
    # Peak angle over the entire run including the start.
    stats.peak_deg = degrees_from_angle(float(np.max(np.abs(position))))
    stats.bumper_deg = degrees_from_angle(bumper_asymptote_rad)
    stats.margin_deg = stats.bumper_deg - stats.peak_deg

    peak_positive = max(0.0, float(np.max(window_position)))
    peak_negative = max(0.0, float(np.max(-window_position)))
    stats.amplitude_positive_deg = degrees_from_angle(peak_positive)
    stats.amplitude_negative_deg = -degrees_from_angle(peak_negative)
    stats.speed_max_rad_s = float(np.max(np.abs(window_speed)))
    stats.power_w = float(np.mean(window_voltage * window_current))
    stats.voltage_max_v = float(np.max(np.abs(window_voltage)))
    stats.saturation_percent = 100.0 * float(
        np.count_nonzero(np.abs(window_output) >= OUTPUT_LIMIT)) / \
        len(window_output)

    # 0-crossings delimit frames.
    sign = np.signbit(window_position)
    crossings = np.nonzero(sign[:-1] != sign[1:])[0]
    stats.fps = 0.0
    stats.frame_min_ms = 0.0
    stats.frame_max_ms = 0.0
    if len(crossings) >= 2:
        gaps_ns = np.diff(crossings) * CONTROLLER_STEP_NS
        stats.frame_min_ms = 1.0e-6 * float(np.min(gaps_ns))
        stats.frame_max_ms = 1.0e-6 * float(np.max(gaps_ns))
        span_ns = CONTROLLER_STEP_NS * int(crossings[-1] - crossings[0])
        stats.fps = 1.0e9 * (len(crossings) - 1) / span_ns

    # Linearity in the center ±7.5°: max deviation from the constant-speed
    # line through each 0-crossing.
    stats.center_error_deg = math.nan
    if center_speed_rad_s is not None and center_speed_rad_s > 0.0:
        center_error_max = 0.0
        half_center_entries = round(angle_from_degrees(7.5) /
                                    center_speed_rad_s / CONTROLLER_DT)
        size = len(window_position)
        for center in crossings:
            center = int(center)
            expected_speed = math.copysign(
                center_speed_rad_s, window_position[min(center + 1,
                                                        size - 1)])
            low = -min(center, half_center_entries)
            high = min(half_center_entries, size - 1 - center)
            offsets = np.arange(low, high + 1)
            expected = CONTROLLER_DT * offsets * expected_speed
            deviation = np.abs(window_position[center + low:
                                               center + high + 1] - expected)
            center_error_max = max(center_error_max, float(np.max(deviation)))
        stats.center_error_deg = degrees_from_angle(center_error_max)

    return stats


def print_human(name, stats, center_speed_rad_s, frame_duration_ms,
                error=False, file=None):
    def emit(line):
        print(line, file=file)

    emit("=== %s ===" % name)
    if error:
        emit("CONTROLLER ERROR: the run stopped early")
    if frame_duration_ms:
        emit("frame rate            : %.3f FPS (target %.3f)" %
             (stats.fps, 1.0e3 / frame_duration_ms))
        emit("frame duration        : min %.3f ms, max %.3f ms "
             "(target %.1f ms)" %
             (stats.frame_min_ms, stats.frame_max_ms, frame_duration_ms))
    else:
        emit("frame rate            : %.3f FPS" % stats.fps)
        emit("frame duration        : min %.3f ms, max %.3f ms" %
             (stats.frame_min_ms, stats.frame_max_ms))
    emit("steady amplitude      : %+.2f° .. %+.2f°" %
         (stats.amplitude_negative_deg, stats.amplitude_positive_deg))
    emit("peak angle (whole run): %.2f°  (bumper asymptote %.1f°, margin "
         "%.2f°)" % (stats.peak_deg, stats.bumper_deg, stats.margin_deg))
    if center_speed_rad_s:
        emit("max speed             : %.2f rad/s (%.0f°/s), center speed "
             "target %.1f rad/s" %
             (stats.speed_max_rad_s,
              degrees_from_angle(stats.speed_max_rad_s), center_speed_rad_s))
        emit("center linearity      : max error %.3f° within ±7.5° of center"
             % stats.center_error_deg)
    else:
        emit("max speed             : %.2f rad/s (%.0f°/s)" %
             (stats.speed_max_rad_s,
              degrees_from_angle(stats.speed_max_rad_s)))
    emit("average coil power    : %.3f W" % stats.power_w)
    emit("max drive voltage     : %.2f V (limit 10.00 V)" %
         stats.voltage_max_v)
    emit("drive saturation      : %.2f %% of iterations at the ±10 V clamp" %
         stats.saturation_percent)
    emit("")


def to_record(name, stats, duration_s, center_speed_rad_s, frame_duration_ms,
              error, log_path):
    return {
        "name": name,
        "error": error,
        "duration_s": duration_s,
        "frame_target_ms": frame_duration_ms,
        "center_speed_target": center_speed_rad_s,
        "fps": stats.fps,
        "frame_min_ms": stats.frame_min_ms,
        "frame_max_ms": stats.frame_max_ms,
        "amplitude_negative_deg": stats.amplitude_negative_deg,
        "amplitude_positive_deg": stats.amplitude_positive_deg,
        "peak_deg": stats.peak_deg,
        "bumper_deg": stats.bumper_deg,
        "margin_deg": stats.margin_deg,
        "speed_max_rad_s": stats.speed_max_rad_s,
        # None, not NaN: NaN is invalid JSON and browsers reject it.
        "center_error_deg": (None if math.isnan(stats.center_error_deg)
                             else stats.center_error_deg),
        "power_w": stats.power_w,
        "voltage_max_v": stats.voltage_max_v,
        "saturation_percent": stats.saturation_percent,
        "log_path": log_path,
    }


def to_json(name, stats, duration_s, center_speed_rad_s, frame_duration_ms,
            error, log_path):
    return json.dumps(to_record(name, stats, duration_s, center_speed_rad_s,
                                frame_duration_ms, error, log_path))
