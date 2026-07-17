"""Builds plan_entirety_t tables from high-level parameters.

This is a port of the compile-time math in plan.c: DEFINE_PLAN_CONSTANT for
the constant-speed profiles and the PLAN_10_FPS_SLOW_CENTER calculation for
the slow-center profiles.  The formulas keep the C evaluation order so the
resulting doubles match the firmware.
"""

import math

from .firmware import ITERATION_PERIOD_S, TIME_UNIT_S, LoopConfig, f32


class PlanEndpoint:
    """plan_endpoint_t.  Time in 2⁻³² s, position in encoder counts, speed in
    counts per 2⁻³² s."""

    __slots__ = ("final", "time", "inverse_duration", "position", "speed")

    def __init__(self, final, time, inverse_duration, position, speed):
        self.final = final
        self.time = time
        self.inverse_duration = inverse_duration
        self.position = position
        self.speed = speed


class PlanEntirety:
    """plan_entirety_t."""

    __slots__ = ("loop_config", "start_cycle_count", "start_speed",
                 "inverse_total_duration", "start_position", "total_duration",
                 "endpoints")


def build_constant(half_bounce_duration_s, entire_duration_s, bounce_start,
                   gain_position_v_deg, gain_speed_v_s_deg):
    """DEFINE_PLAN_CONSTANT: a constant speed portion covering most of the
    travel, with two constant-jerk portions that reverse the speed at the
    ends.  `bounce_start' is in encoder counts."""
    half_bounce = int(half_bounce_duration_s / TIME_UNIT_S)
    constant_duration = int(entire_duration_s / TIME_UNIT_S) - 2 * half_bounce
    if constant_duration <= 0:
        raise ValueError(
            "entire_duration_s must be more than twice half_bounce_duration_s")
    constant_speed = 2.0 * bounce_start / constant_duration
    top = bounce_start + (2.0 / 3.0 * constant_speed * half_bounce)

    plan = PlanEntirety()
    plan.loop_config = LoopConfig(gain_position_v_deg, gain_speed_v_s_deg)
    plan.start_cycle_count = int(TIME_UNIT_S / ITERATION_PERIOD_S *
                                 (half_bounce + constant_duration))
    plan.start_speed = f32(ITERATION_PERIOD_S / TIME_UNIT_S * constant_speed)
    plan.inverse_total_duration = int(2.0 ** 63 / 1.0e9 / entire_duration_s)
    plan.start_position = int(bounce_start)
    plan.total_duration = constant_duration + 2 * half_bounce
    plan.endpoints = [
        PlanEndpoint(False, 0,
                     1.0 / half_bounce, -top, 0.0),
        PlanEndpoint(False, half_bounce,
                     1.0 / constant_duration, -bounce_start, constant_speed),
        PlanEndpoint(False, half_bounce + constant_duration,
                     1.0 / half_bounce, bounce_start, constant_speed),
        PlanEndpoint(True, (2 * half_bounce) + constant_duration,
                     math.nan, top, 0.0),
    ]
    return plan


def build_slow_center(transition_jerk_duration_s,
                      transition_acceleration_duration_s,
                      half_bounce_duration_s, const_slow_half_duration_s,
                      entire_duration_s, bounce_start, slow_top,
                      gain_position_v_deg, gain_speed_v_s_deg):
    """PLAN_10_FPS_SLOW_CENTER: constant-speed ends, a slower constant speed
    in the center, and jerk/acceleration/jerk transitions in between.
    `bounce_start' and `slow_top' are in encoder counts."""
    tj = int(transition_jerk_duration_s / TIME_UNIT_S)
    ta = int(transition_acceleration_duration_s / TIME_UNIT_S)
    hb = int(half_bounce_duration_s / TIME_UNIT_S)
    cs = int(const_slow_half_duration_s / TIME_UNIT_S)
    total = int(entire_duration_s / TIME_UNIT_S)
    remaining = total - (4 * tj) - (2 * hb) - (2 * ta) - (2 * cs)
    if remaining <= 0:
        raise ValueError("the transition, bounce, and slow parts do not fit "
                         "in entire_duration_s")
    cf = remaining // 2

    slow_top = int(slow_top)
    speed_slow = float(slow_top) / cs
    speed_fast = (bounce_start - (tj + cs + 0.5 * ta) * speed_slow) / \
        (tj + cf + 0.5 * ta)
    speed_2 = ((0.5 * tj + ta) * speed_fast + 0.5 * tj * speed_slow) / \
        (tj + ta)
    speed_3 = (0.5 * tj * speed_fast + (0.5 * tj + ta) * speed_slow) / \
        (tj + ta)
    position_1 = ((tj + 0.5 * ta) * speed_fast) + \
        ((tj + cs + 0.5 * ta) * speed_slow)
    position_2 = ((0.5 * ta + tj / 6.0 / (tj + ta) * tj) *
                  (speed_fast - speed_slow)) + \
        ((tj + ta + cs) * speed_slow)
    top = bounce_start + (2.0 / 3.0 * speed_fast * hb)
    position_3 = (tj / 6.0 / (tj + ta) * tj * (speed_fast - speed_slow)) + \
        ((tj + cs) * speed_slow)

    plan = PlanEntirety()
    plan.loop_config = LoopConfig(gain_position_v_deg, gain_speed_v_s_deg)
    plan.start_cycle_count = int(TIME_UNIT_S / ITERATION_PERIOD_S *
                                 (total - hb))
    plan.start_speed = f32(ITERATION_PERIOD_S / TIME_UNIT_S * speed_fast)
    plan.inverse_total_duration = int(2.0 ** 63 / 1.0e9 / entire_duration_s)
    plan.start_position = int(bounce_start)
    plan.total_duration = total
    plan.endpoints = [
        PlanEndpoint(False, 0, 1.0 / hb, -top, 0.0),
        PlanEndpoint(False, hb, 1.0 / cf, -bounce_start, speed_fast),
        PlanEndpoint(False, hb + cf, 1.0 / tj, -position_1, speed_fast),
        PlanEndpoint(False, hb + cf + tj, 1.0 / ta, -position_2, speed_2),
        PlanEndpoint(False, hb + cf + tj + ta, 1.0 / tj, -position_3,
                     speed_3),
        PlanEndpoint(False, hb + cf + (2 * tj) + ta, 0.5 / cs, -slow_top,
                     speed_slow),
        PlanEndpoint(False, hb + cf + (2 * tj) + ta + (2 * cs), 1.0 / tj,
                     slow_top, speed_slow),
        PlanEndpoint(False, hb + cf + (3 * tj) + ta + (2 * cs), 1.0 / ta,
                     position_3, speed_3),
        PlanEndpoint(False, hb + cf + (3 * tj) + (2 * ta) + (2 * cs),
                     1.0 / tj, position_2, speed_2),
        PlanEndpoint(False, hb + cf + (4 * tj) + (2 * ta) + (2 * cs),
                     1.0 / cf, position_1, speed_fast),
        PlanEndpoint(False, hb + (2 * cf) + (4 * tj) + (2 * ta) + (2 * cs),
                     1.0 / hb, bounce_start, speed_fast),
        PlanEndpoint(True, total, math.nan, top, 0.0),
    ]
    return plan
