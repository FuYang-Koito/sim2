"""Diagnostic plots of a simulation run.

Two PNG figures: an overview of the whole run and a zoom into the steady
state.  Single light-mode styling; colors come from the validated reference
palette (actual = blue, command = green, drive = orange, current = violet;
the only pair sharing a panel, blue + green, is a validated adjacent pair).
"""

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt

from .plant import degrees_from_angle

_SURFACE = "#fcfcfb"
_TEXT_PRIMARY = "#0b0b0b"
_TEXT_SECONDARY = "#52514e"
_GRID = "#e4e3df"
_AXIS = "#c9c8c2"
_REFERENCE = "#a7a69e"
_ACTUAL = "#2a78d6"
_COMMAND = "#008300"
_DRIVE = "#eb6834"
_CURRENT = "#4a3aa7"


def _style_axis(ax):
    ax.set_facecolor(_SURFACE)
    ax.grid(True, color=_GRID, linewidth=0.6)
    ax.set_axisbelow(True)
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    for side in ("left", "bottom"):
        ax.spines[side].set_color(_AXIS)
    ax.tick_params(colors=_TEXT_SECONDARY, labelsize=8)
    ax.yaxis.label.set_color(_TEXT_SECONDARY)
    ax.yaxis.label.set_fontsize(9)
    ax.xaxis.label.set_color(_TEXT_SECONDARY)
    ax.xaxis.label.set_fontsize(9)


def _legend(ax):
    ax.legend(loc="upper right", frameon=False, fontsize=8,
              labelcolor=_TEXT_PRIMARY)


def _plot_position(ax, result, bumper_deg, show_commands):
    position_deg = degrees_from_angle(result.position_rad)
    if show_commands:
        ax.plot(result.time_s,
                degrees_from_angle(result.position_command_rad),
                color=_COMMAND, linewidth=2, linestyle=(0, (4, 2)),
                label="command")
    ax.plot(result.time_s, position_deg, color=_ACTUAL, linewidth=2,
            label="actual")
    if bumper_deg is not None:
        for sign in (1.0, -1.0):
            ax.axhline(sign * bumper_deg, color=_REFERENCE, linewidth=1,
                       linestyle=(0, (2, 3)))
        ax.text(result.time_s[-1], bumper_deg, " bumper ±%.0f°" % bumper_deg,
                color=_TEXT_SECONDARY, fontsize=7, va="bottom", ha="right")
    ax.set_ylabel("position (°)")
    if show_commands:
        _legend(ax)


def _plot_speed(ax, result, show_commands):
    if show_commands:
        ax.plot(result.time_s, result.speed_command_rad_s, color=_COMMAND,
                linewidth=2, linestyle=(0, (4, 2)), label="command")
    ax.plot(result.time_s, result.speed_rad_s, color=_ACTUAL, linewidth=2,
            label="actual")
    ax.set_ylabel("speed (rad/s)")
    if show_commands:
        _legend(ax)


def _slice(result, start_s):
    import copy

    trimmed = copy.copy(result)
    keep = result.time_s >= start_s
    for field in ("time_s", "position_rad", "speed_rad_s", "current_a",
                  "z_found", "voltage_v", "output_counts",
                  "position_command_rad", "speed_command_rad_s"):
        setattr(trimmed, field, getattr(result, field)[keep])
    return trimmed


def plot_run(result, plan_spec, plant, out_dir, name):
    """Write the overview and steady-state zoom PNGs; returns their paths."""
    import os

    bumper_deg = degrees_from_angle(plant.bumper_asymptote)
    paths = []

    fig, axes = plt.subplots(4, 1, figsize=(10, 8), sharex=True)
    fig.patch.set_facecolor(_SURFACE)
    _plot_position(axes[0], result, bumper_deg, show_commands=False)
    _plot_speed(axes[1], result, show_commands=False)
    axes[2].plot(result.time_s, result.voltage_v, color=_DRIVE, linewidth=2)
    axes[2].set_ylabel("drive voltage (V)")
    axes[3].plot(result.time_s, result.current_a, color=_CURRENT, linewidth=2)
    axes[3].set_ylabel("coil current (A)")
    axes[3].set_xlabel("time (s)")
    for ax in axes:
        _style_axis(ax)
    fig.suptitle("%s — whole run" % name, color=_TEXT_PRIMARY, fontsize=11)
    fig.tight_layout(rect=(0, 0, 1, 0.97))
    path = os.path.join(out_dir, "plot-%s-overview.png" % name)
    fig.savefig(path, dpi=150, facecolor=_SURFACE)
    plt.close(fig)
    paths.append(path)

    # Zoom into the last ~2.5 back-and-forth periods of the steady state.
    if plan_spec.frame_duration_ms:
        window_s = 5.0e-3 * plan_spec.frame_duration_ms
    else:
        window_s = 0.25
    zoom = _slice(result, max(0.0, result.time_s[-1] - window_s))
    fig, axes = plt.subplots(3, 1, figsize=(10, 6.5), sharex=True)
    fig.patch.set_facecolor(_SURFACE)
    _plot_position(axes[0], zoom, bumper_deg, show_commands=True)
    _plot_speed(axes[1], zoom, show_commands=True)
    axes[2].plot(zoom.time_s, zoom.voltage_v, color=_DRIVE, linewidth=2)
    axes[2].set_ylabel("drive voltage (V)")
    axes[2].set_xlabel("time (s)")
    for ax in axes:
        _style_axis(ax)
    fig.suptitle("%s — steady state" % name, color=_TEXT_PRIMARY,
                 fontsize=11)
    fig.tight_layout(rect=(0, 0, 1, 0.96))
    path = os.path.join(out_dir, "plot-%s-steady.png" % name)
    fig.savefig(path, dpi=150, facecolor=_SURFACE)
    plt.close(fig)
    paths.append(path)

    return paths
