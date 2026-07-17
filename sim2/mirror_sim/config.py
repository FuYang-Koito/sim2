"""Loads the user-supplied YAML files: the plan and the physical parameters.

The plan file gives the high-level trajectory parameters (the same numbers
that appear in plan.c) and the loop gains; the physical file gives the plant
model of the hardware.  Unknown keys are rejected so typos do not silently
fall back to defaults.
"""

import math
import os

import yaml

from . import plan as plan_builders
from .firmware import ENCODER_RESOLUTION_COUNT_DEG
from .plant import Plant, angle_from_degrees


class ConfigError(ValueError):
    pass


class PlanSpec:
    """The built plan plus the statistics references that ride along."""

    __slots__ = ("name", "entirety", "center_speed_rad_s",
                 "frame_duration_ms")


def _load_mapping(path):
    try:
        with open(path) as f:
            data = yaml.safe_load(f)
    except OSError as e:
        raise ConfigError("cannot read %s: %s" % (path, e)) from e
    except yaml.YAMLError as e:
        raise ConfigError("%s is not valid YAML: %s" % (path, e)) from e
    if not isinstance(data, dict):
        raise ConfigError("%s must contain a YAML mapping" % path)
    return data


def _take_number(data, key, path, default=None, minimum=None):
    if key not in data:
        if default is None:
            raise ConfigError("%s: missing required key `%s'" % (path, key))
        return default
    value = data.pop(key)
    try:
        number = float(value)
    except (TypeError, ValueError):
        raise ConfigError("%s: `%s' must be a number, got %r" %
                          (path, key, value)) from None
    if not math.isfinite(number):
        raise ConfigError("%s: `%s' must be finite" % (path, key))
    if minimum is not None and number <= minimum:
        raise ConfigError("%s: `%s' must be greater than %g" %
                          (path, key, minimum))
    return number


def _reject_unknown(data, path):
    if data:
        raise ConfigError("%s: unknown key(s): %s" %
                          (path, ", ".join(sorted(map(str, data)))))


def load_plan(path):
    data = _load_mapping(path)
    spec = PlanSpec()
    spec.name = str(data.pop("name",
                             os.path.splitext(os.path.basename(path))[0]))
    plan_type = data.pop("type", None)
    if plan_type not in ("constant", "slow_center"):
        raise ConfigError("%s: `type' must be `constant' or `slow_center', "
                          "got %r" % (path, plan_type))

    half_bounce_duration_s = _take_number(data, "half_bounce_duration_s",
                                          path, minimum=0.0)
    entire_duration_s = _take_number(data, "entire_duration_s", path,
                                     minimum=0.0)
    bounce_start_deg = _take_number(data, "bounce_start_deg", path,
                                    minimum=0.0)
    gain_position_v_deg = _take_number(data, "gain_position_v_deg", path)
    gain_speed_v_s_deg = _take_number(data, "gain_speed_v_s_deg", path)
    # BOUNCE_START in plan.c: encoder counts.
    bounce_start = ENCODER_RESOLUTION_COUNT_DEG * bounce_start_deg

    if plan_type == "constant":
        spec.entirety = plan_builders.build_constant(
            half_bounce_duration_s, entire_duration_s, bounce_start,
            gain_position_v_deg, gain_speed_v_s_deg)
    else:
        transition_jerk_duration_s = _take_number(
            data, "transition_jerk_duration_s", path, minimum=0.0)
        transition_acceleration_duration_s = _take_number(
            data, "transition_acceleration_duration_s", path, minimum=0.0)
        const_slow_half_duration_s = _take_number(
            data, "const_slow_half_duration_s", path, minimum=0.0)
        slow_top_deg = _take_number(data, "slow_top_deg", path, minimum=0.0)
        # SLOW_TOP in plan.c: (int32_t)(counts), truncated.
        slow_top = int(ENCODER_RESOLUTION_COUNT_DEG * slow_top_deg)
        spec.entirety = plan_builders.build_slow_center(
            transition_jerk_duration_s, transition_acceleration_duration_s,
            half_bounce_duration_s, const_slow_half_duration_s,
            entire_duration_s, bounce_start, slow_top,
            gain_position_v_deg, gain_speed_v_s_deg)

    spec.center_speed_rad_s = _take_number(data, "center_speed_rad_s", path,
                                           default=0.0)
    if spec.center_speed_rad_s <= 0.0:
        spec.center_speed_rad_s = None
    spec.frame_duration_ms = _take_number(data, "frame_duration_ms", path,
                                          default=0.0)
    if spec.frame_duration_ms <= 0.0:
        spec.frame_duration_ms = None
    _reject_unknown(data, path)
    return spec


def load_physical(path):
    data = _load_mapping(path)
    name = str(data.pop("name",
                        os.path.splitext(os.path.basename(path))[0]))
    plant = Plant(
        bumper_asymptote_rad=angle_from_degrees(
            _take_number(data, "bumper_asymptote_deg", path, minimum=0.0)),
        moment_of_inertia=_take_number(data, "moment_of_inertia_kg_m2", path,
                                       minimum=0.0),
        bumper_torque_factor=_take_number(
            data, "bumper_torque_factor_nm_rad3", path, default=2.0e-4),
        resistance=_take_number(data, "resistance_ohm", path, default=6.3,
                                minimum=0.0),
        inductance=_take_number(data, "inductance_h", path, default=3.15e-3,
                                minimum=0.0),
        kv=_take_number(data, "kv_rad_s_v", path, default=31.5, minimum=0.0),
        initial_position_rad=_take_number(data, "initial_position_rad", path,
                                          default=0.16),
        name=name)
    _reject_unknown(data, path)
    return plant
