#pragma once

// This file contains things that are used by the part that computes how to
// control the motion.  Other parts that use the part should use the file not
// named internal instead.

#include <stdint.h>

#include "../motion_compute.h"

#ifdef __cplusplus
extern "C" {
#endif

// The parameters are position gain in V / deg and speed error gain in V s /
// deg.
#define LOOP_CONFIG(GAIN_POSITION_KP_V_DEG, GAIN_SPEED_V_S_DEG)            \
  {                                                                        \
      .gain_position_p = OUTPUT_FILTER_B0 / ENCODER_RESOLUTION_COUNT_DEG / \
                         DRIVE_INCREMENT_V * (GAIN_POSITION_KP_V_DEG),     \
      .gain_speed_p = OUTPUT_FILTER_B0 / ITERATION_PERIOD_S /              \
                      ENCODER_RESOLUTION_COUNT_DEG / DRIVE_INCREMENT_V *   \
                      (GAIN_SPEED_V_S_DEG),                                \
      .output_filter =                                                     \
          {                                                                \
              .b1 = OUTPUT_FILTER_B1 / OUTPUT_FILTER_B0,                   \
              .b2 = OUTPUT_FILTER_B2 / OUTPUT_FILTER_B0,                   \
              .a1 = OUTPUT_FILTER_A1,                                      \
              .a2 = OUTPUT_FILTER_A2,                                      \
          },                                                               \
  }

// The gains for the changing speed profile and the start.
// Kp in V / deg.
static const double GAIN_LARGE_POSITION_KP_V_DEG = 25.0;
// Speed error gain in V s / deg.
static const double GAIN_LARGE_SPEED_V_S_DEG = 63.0e-3;

// Coefficients for the output filter.  It is a 2-pole digital biquad filter.
// The transfer function is:
//
//   (b0 + b1 * z**-1 + b2 * z**-2) / (1 + a1 * z**-1 + a2 * z**-1)
//
// It is a low-pass butterworth with a cutoff at 1 kHz.  The coefficients are
// calculated with SciPy.
//
//  scipy.signal.butter(2, 1.0e3, output='sos', fs=50.0e3)
static const double OUTPUT_FILTER_B0 = 3.62168151492864169e-03,
                    OUTPUT_FILTER_B1 = 7.24336302985728337e-03,
                    OUTPUT_FILTER_B2 = 3.62168151492864169e-03,
                    OUTPUT_FILTER_A1 = -1.82269492519630805e+00,
                    OUTPUT_FILTER_A2 = 8.37181651256022619e-01;

// The encoder resolution in counts per degree.
static const double ENCODER_RESOLUTION_COUNT_DEG = 2048.0;
// The voltage applied to the coil for every DAC count.  The reference is
// 2.5 V.  The amplifier has a gain of 26 dB.
static const double DRIVE_INCREMENT_V = 2.5 * 0x1.0p-16 * 20.0;
// The max output in counts.
static const int16_t OUTPUT_LIMIT = (int16_t)(10.0 / DRIVE_INCREMENT_V);

// For computing the drive amplitude.
typedef struct {
  // States for the output filter.
  float filter_s1, filter_s2;
} loop_state_t;
typedef struct {
  // A 2-pole digital biquad filter.  The transfer function is:
  //
  //   (1 + b1 * z**-1 + b2 * z**-2) / (1 + a1 * z**-1 + a2 * z**-1)
  float b1, b2, a1, a2;
} loop_config_filter_t;
typedef struct {
  // All in raw units.  Position is in counts.  Time is in iteration cycles.
  // Other units are some powers of them.  The user should multiply the desired
  // gains by b0 of the output filter to get the numbers to put here.
  float gain_position_p, gain_speed_p;
  // The output filter.
  loop_config_filter_t output_filter;
} loop_config_t;
typedef struct {
  // In units of encoder counts divided by iteration cycles to some power.
  float speed, voltage;
  int32_t position;
  const loop_config_t* config;
  // The trajectory is complete.  When set, the program still uses the other
  // fields in this iteration but starts a new piece of the trajectory with the
  // iteration counter being 1 and the direction inverted from the next
  // iteration.
  bool done;
} plan_instataneous_t;

// The plan is divided into segments each of which have a constant jerk.  Each
// segment is described with the state at the start of the segment and the state
// at the end of the segment.
typedef struct {
  // This endpoint is the last one in the plan.
  bool final;
  // Time since start of the first segment in 2⁻³² s.
  uint32_t time;
  // The inverse of the duration from this endpoint to the next.  Since the
  // duration is in 2⁻³² s, this number is in 2³² / s.
  double inverse_duration;
  // In encoder counts.
  double position;
  // In encoder ticks per 2⁻³² s.
  double speed;
} plan_endpoint_t;
typedef struct {
  loop_config_t loop_config;
  // The number that the iteration counter should be set to when the ramp at the
  // start is complete.  It should point to the start of the bouncing part.
  uint32_t start_cycle_count;
  // The speed for the ramp at the start.
  float start_speed;
  // 2⁶⁴ ns divided by the back-and-forth duration.  That is, 2³² ns divided by
  // the 1-way duration.
  uint64_t inverse_total_duration;
  // The position at which the ramp at the start should end.
  int32_t start_position;
  // In 2⁻³² s.
  uint32_t total_duration;
  plan_endpoint_t endpoints[];
} plan_entirety_t;

// Find the plan according to a number configured in the flash memory.  Returns
// a pointer to a static variable.
const plan_entirety_t* motion_compute_plan_entirety(uint8_t profile);
struct motion_drive motion_compute_loop_iteration(loop_state_t* state,
                                                  plan_instataneous_t plan,
                                                  int32_t actual_position,
                                                  float actual_speed);
// Find the instantaneous plan according to the entire plan.  The time should be
// in 2⁻³² s.  It is not in iteration cycles, so there is more granularity when
// the duration of the entire trajectory is adjusted to synchronize it to the
// network.  The invert argument means that the speed and position should
// negate.  The parts of the plan are always traversed in the same order.
plan_instataneous_t motion_compute_interpolate_plan(
    const plan_entirety_t* entirety, uint32_t time, bool invert);

#ifdef __cplusplus
}
#endif
