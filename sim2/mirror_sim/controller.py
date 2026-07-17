"""Port of the firmware motion controller.

`loop_iteration' and `interpolate_plan' come from loop.c; the `Controller'
state machine comes from motion_compute.c.  Everything the firmware computes
in float is done here in numpy float32, everything it computes in double is
done in Python floats, and the fixed-point time scaling uses the same
wrapping integer arithmetic, so the port tracks the firmware bit for bit.
"""

import numpy as np

from .firmware import (BEFORE_Z_AMPLITUDE_COUNTS, BEFORE_Z_HALF_PERIOD_CYCLES,
                       GAIN_LARGE_SPEED_V_S_DEG, ITERATION_PERIOD_S,
                       OUTPUT_LIMIT, LoopConfig, f32)

_MASK32 = 0xFFFFFFFF
_MASK64 = 0xFFFFFFFFFFFFFFFF

# For converting the speed from per 2⁻³² s to per iteration period (loop.c).
_SPEED_SCALE = ITERATION_PERIOD_S / 2.0 ** -32
# motion_compute.c: (uint64_t)(0x1.0p31 / 0x1.0p-32 * ITERATION_PERIOD_S).
_TIME_FACTOR = int(2.0 ** 31 / 2.0 ** -32 * ITERATION_PERIOD_S)

_F32_ZERO = f32(0.0)
_F32_ONE = f32(1.0)
_F32_2P31 = f32(2.0 ** -31)
_OUTPUT_LIMIT_F32 = f32(OUTPUT_LIMIT)

_ZERO_CONFIG = LoopConfig.zero()
_START_RAMP_CONFIG = LoopConfig(0.0, GAIN_LARGE_SPEED_V_S_DEG)


class MotionFeedback:
    """struct motion_feedback."""

    __slots__ = ("speed", "position", "z_found", "wall_clock_ns")

    def __init__(self, speed, position, z_found, wall_clock_ns):
        self.speed = speed              # float32, counts per iteration cycle
        self.position = position        # int, encoder counts
        self.z_found = z_found
        self.wall_clock_ns = wall_clock_ns


class MotionDrive:
    """struct motion_drive."""

    __slots__ = ("output", "error", "target_position", "target_speed")

    def __init__(self, output=0, error=False, target_position=0,
                 target_speed=_F32_ZERO):
        self.output = output
        self.error = error
        self.target_position = target_position
        self.target_speed = target_speed


class _PlanInstantaneous:
    """plan_instataneous_t."""

    __slots__ = ("speed", "voltage", "position", "config", "done")

    def __init__(self, speed=_F32_ZERO, voltage=_F32_ZERO, position=0,
                 config=None, done=False):
        self.speed = speed
        self.voltage = voltage
        self.position = position
        self.config = config
        self.done = done


def _interpolate_plan_segment(since_start, duration, inverse_duration,
                              start_position, end_position, start_speed,
                              end_speed):
    # interpolatePlanSegment in loop.c: a quintic Hermite evaluated in a form
    # that stays accurate near the segment center.
    unnormalized_time = float((2 * since_start) - duration)
    normalized_time = inverse_duration * unnormalized_time

    window = (1.0 + normalized_time) * (1.0 - normalized_time)
    position = int(round(
        (-0.125 * (start_speed + end_speed) * unnormalized_time * window
         + float(since_start - duration) * float(since_start) *
         ((end_speed - start_speed) * 0.5 * inverse_duration))
        + (0.5 * (start_position + end_position)
           + normalized_time * (end_position - start_position) *
           (0.5 + window * 0.25))))
    speed = f32(((start_speed + end_speed) *
                 (0.5 * _SPEED_SCALE - window * (0.75 * _SPEED_SCALE)))
                + ((end_speed - start_speed) * (0.5 * _SPEED_SCALE) *
                   normalized_time)
                + ((end_position - start_position) * window *
                   (1.5 * _SPEED_SCALE) * inverse_duration))
    return position, speed


def interpolate_plan(entirety, time, invert):
    """motion_compute_interpolate_plan: `time' is in 2⁻³² s (uint32)."""
    endpoints = entirety.endpoints
    for i in range(len(endpoints) - 1):
        this_point = endpoints[i]
        next_point = endpoints[i + 1]
        if time < next_point.time or next_point.final:
            done = next_point.final and time >= next_point.time
            position, speed = _interpolate_plan_segment(
                (time - this_point.time) & _MASK32,
                (next_point.time - this_point.time) & _MASK32,
                this_point.inverse_duration, this_point.position,
                next_point.position, this_point.speed, next_point.speed)
            break
    else:
        raise AssertionError("plan endpoints table has no final entry")
    if invert:
        position = -position
        speed = -speed
    return _PlanInstantaneous(speed=speed, position=position,
                              config=entirety.loop_config, done=done)


def loop_iteration(state, plan, actual_position, actual_speed):
    """motion_compute_loop_iteration: PD terms, biquad output filter
    (transposed direct form 2), feed-forward voltage, and the ±10 V clamp.
    `state' is [s1, s2] float32.  All arithmetic in float32 like the C
    floats."""
    config = plan.config
    position_term = config.gain_position_p * f32(plan.position -
                                                 actual_position)
    speed_term = config.gain_speed_p * (plan.speed - actual_speed)
    unfiltered = position_term + speed_term

    filtered = unfiltered + state[0]
    state[0] = state[1] + (config.b1 * unfiltered) - (config.a1 * filtered)
    state[1] = (config.b2 * unfiltered) - (config.a2 * filtered)

    unlimited = plan.voltage + filtered
    # apply_limit / fminimum_magf: clamp the magnitude to OUTPUT_LIMIT.
    if np.isnan(unlimited):
        return MotionDrive(error=True)
    if abs(unlimited) < _OUTPUT_LIMIT_F32:
        limited = unlimited
    else:
        limited = f32(np.copysign(_OUTPUT_LIMIT_F32, unlimited))

    return MotionDrive(output=int(np.rint(limited)),
                       target_position=plan.position,
                       target_speed=plan.speed)


_STATE_BEFORE_Z = 0
_STATE_START_RAMP = 1
_STATE_DOWN_RAMP = 2
_STATE_UP_RAMP = 3


class Controller:
    """The per-axis controller state machine (motion_compute.c): open-loop
    square wave until the encoder index is found, a speed-only ramp to the
    trajectory start, then alternating up / down ramps interpolated from the
    plan and re-scaled every half cycle to stay locked to the wall clock."""

    def __init__(self, plan_entirety):
        self._plan = plan_entirety
        self.init()

    def init(self):
        # motion_compute_init.
        self._wall_clock_ns_start = 0
        self._loop_state = [_F32_ZERO, _F32_ZERO]
        self._iteration_counter = 0
        self._state = _STATE_BEFORE_Z

    def _cycle_scale(self):
        # cycle_scale: the extra duration of the previous cycle relative to
        # the wall clock, in s.31, clamped, turned into time / speed scales.
        product = (self._plan.inverse_total_duration *
                   self._wall_clock_ns_start) & _MASK64
        if self._state == _STATE_DOWN_RAMP:
            product = (product + 0x8000000000000000) & _MASK64
        extra = product >> 32
        if extra >= 0x80000000:
            extra -= 0x100000000
        if extra <= -0x10000000:
            extra = -0x10000000
        elif extra >= 0x10000000:
            extra = 0x10000000
        scale_time = 0x80000000 - extra
        scale_speed = _F32_ONE - (_F32_2P31 * f32(extra))
        return scale_time, scale_speed

    def _iter_before_z(self, sensors):
        voltage = BEFORE_Z_AMPLITUDE_COUNTS
        if self._iteration_counter >= BEFORE_Z_HALF_PERIOD_CYCLES:
            voltage = -voltage
        # The closed-loop state is only entered when an entire open-loop
        # period completes, so the position is near the starting target.
        if self._iteration_counter >= 2 * BEFORE_Z_HALF_PERIOD_CYCLES:
            self._iteration_counter = 0
            if sensors.z_found:
                self._state = _STATE_START_RAMP
        return _PlanInstantaneous(voltage=f32(voltage), config=_ZERO_CONFIG)

    def iterate(self, sensors):
        """motion_compute_iterate for a nonzero profile."""
        if self._iteration_counter == 0:
            self._wall_clock_ns_start = sensors.wall_clock_ns
        if self._iteration_counter < _MASK32:
            self._iteration_counter += 1

        if self._state == _STATE_BEFORE_Z:
            self._wall_clock_ns_start = 0
            plan_instantaneous = self._iter_before_z(sensors)
        elif self._state == _STATE_START_RAMP:
            self._wall_clock_ns_start = 0
            plan_instantaneous = _PlanInstantaneous(
                speed=self._plan.start_speed, config=_START_RAMP_CONFIG)
            # The first ramp does not start from a fixed place.  The actual
            # position instead of time is used to find out when it ends.
            if sensors.position >= self._plan.start_position:
                self._iteration_counter = self._plan.start_cycle_count
                self._state = _STATE_UP_RAMP
        else:
            scale_time, scale_speed = self._cycle_scale()
            time = ((_TIME_FACTOR * self._iteration_counter) & _MASK64) \
                // scale_time
            plan_instantaneous = interpolate_plan(
                self._plan, time & _MASK32,
                self._state == _STATE_DOWN_RAMP)
            plan_instantaneous.speed = plan_instantaneous.speed / scale_speed
            if plan_instantaneous.done:
                self._iteration_counter = 0
                self._state = (_STATE_UP_RAMP
                               if self._state == _STATE_DOWN_RAMP
                               else _STATE_DOWN_RAMP)

        return loop_iteration(self._loop_state, plan_instantaneous,
                              sensors.position, sensors.speed)
