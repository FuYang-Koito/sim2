# Constant-Speed Profile Parameter Sweep Tool

A small local web UI to study how the **constant-speed profile parameters** in
[`plan.c`](../vitis/real-time/src/motion_compute/plan.c) affect the mirror's
power consumption and tracking accuracy:

- the two loop-gain multipliers (`0.1` / `0.315` on plan.c's `LOOP_CONFIG`),
- the **half-bounce duration**,
- the **entire (frame) duration**,
- the **bounce-start amplitude** (deg).

It runs the **real firmware controller** (`loop.c` / `motion_compute.c` /
`plan.c`, linked in) in closed loop against the **plant model taken verbatim
from `test/test_motion_compute.cpp`**. Each run recompiles the real `plan.c`
with your parameters and re-simulates.

## Run

```bash
cd gain_sim
python3 server.py            # builds on first run, then serves
# open http://localhost:8000/
```

Pick a profile, adjust the parameters, click **运行模拟**. Each run appends a row
to the history table. The "实际编译进固件并仿真" line echoes the values actually
compiled into the plan, read back from the plan struct — so you always see what
was really simulated.

**Overlay comparison**: every run gets a color. Tick the checkbox on any number
of history rows to overlay their reports — the four trajectory charts draw one
line per run in its color, and the metrics panel becomes a comparison table
(metrics × runs) with the best value in each row highlighted. 全选 / 清除勾选
select or clear all. Running a new sim focuses just that record; comparison is
driven entirely by the checkboxes.

Covered profiles (the ones using the constant-speed macro): **1** (20 FPS/100°),
**3** (10 FPS/100°), **4** (20 FPS/120°), **5** (10 FPS/120°). Changing the
profile loads that profile's factory parameters.

## How it works — recompile per run

Unlike the loop gains, most plan parameters are *not* runtime values: they feed
a chain of compile-time derived quantities (constant speed, endpoint
positions/speeds/times). Re-deriving those at runtime would duplicate fragile
math, so instead each run:

1. `server.py` writes the overrides to `build/sim_params.h`,
2. recompiles **only** `plan.c` (`build.sh --plan-only`, ~70 ms) and relinks,
3. runs `sim_runner`, which reads the effective parameters back from the plan.

`plan.c` was parameterised so every tunable input is
`#ifndef SIMPARAM_x #define SIMPARAM_x <production value> #endif`. An ordinary
build defines none of these, so **production firmware is byte-for-byte
identical** — verified by compiling the parameterised default and diffing the
object against the original (`cmp` → identical). Only `plan.c` is touched;
`motion_compute.c` and the controller are unchanged.

## Metrics

Measured over the last 2 s (first 2 s allowed for homing), matching the gtest:

| metric | meaning |
|---|---|
| 平均/峰值功耗 | mean / peak of `drive_voltage × coil_current` (W) |
| 跟踪误差 RMS/峰值 | `actual_position − target_position` (deg) |
| 最大偏摆 / 撞板余量 | peak deflection vs. the magnet-bumper asymptote (deg) |
| 帧周期 / 帧抖动 | measured zero-crossing spacing and its std-dev (ms) |
| 输出饱和占比 | fraction of iterations at the ±10 V output limit |
| 控制器错误 | the controller reported a fault (NaN / saturation runaway) |

Note: the firmware synchronises the motion to the wall clock, which only locks
cleanly for frame durations that divide 1 s evenly (50 ms → 20 FPS, 100 ms →
10 FPS). Other frame durations show sync hunting in the measured frame period —
that is real firmware behaviour, not a simulation artefact.

## Files

- `sim_runner.cpp` — standalone closed-loop sim; reuses the real controller and
  reads the compiled-in parameters back from the plan.
- `build.sh` — full build, and `--plan-only` fast path for per-run rebuilds.
- `server.py` — stdlib HTTP server; POST `/run` writes params, recompiles, runs.
- `index.html` — the UI (self-contained, no external dependencies).
- `build/` — build outputs incl. generated `sim_params.h` (git-ignored).

## Adding more parameters later

To expose additional plan inputs (e.g. the slow-center profiles' transition
durations): wrap the literal in `plan.c` with a `#ifndef SIMPARAM_x` guard,
add it to `PROFILE_MACROS` / the form in the UI, and to the `server.py` mapping.
The recompile machinery already handles everything else.

## Toolchain note

This machine has gcc-11 but the firmware targets GCC 15 / C23. `build.sh`
bridges the blocking C23 features with **compiler flags only**
(`-include stdbool.h`, `-Dauto=__auto_type`, and a build-dir copy of `loop.c`
that uses glibc's `fminimum_magf`). No repo firmware source is edited by the
build. On a GCC 13+ machine these shims are unnecessary.
