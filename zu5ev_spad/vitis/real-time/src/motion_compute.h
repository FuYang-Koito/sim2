#pragma once

// This file contains stuff that the rest of the code needs to use the part for
// figuring out how to control the motion.

#include <stdint.h>

#include "xparameters.h"

#ifdef __cplusplus
extern "C" {
#endif

struct motion_drive {
  // The entire range of this number corresponds to the entire range that the
  // digital-to-analog converter can output.
  int16_t output;
  // This field being set means that something went wrong.  The code in charge
  // of interfacing with the hardware should reset the hardware.  The
  // incremental encoder can receive some noise.  Then it can output a position
  // that is outside the expected range.  Then the output computed from the
  // wrong input position can always be saturated to 1 side.  Recovery involves
  // restarting the hardware and then finding the index position again.
  bool error;
  // The target trajectory.  In internal units.  For debugging.
  int32_t target_position;
  float target_speed;
};

struct motion_feedback {
  // In encoder counts per iteration cycle.
  float speed;
  // In encoder counts.  The number is only used when `z_found' is true.
  int32_t position;
  bool z_found;
  // The ns part of the wall clock when the iteration period started.  It is
  // summed form 2 parts.  The result does not undergo mod 1'000'000'000.  The
  // library treats a number greater than or equal to 1'000'000'000 the same as
  // it minus 1'000'000'000.
  uint32_t wall_clock_ns;
};

// The frequency of the interrupt in clock cycles.
static const unsigned ITERATION_PERIOD_CLOCKS =
    XPAR_TIMER_MOTION_CONTROL_AXI_ACLK / 50000u;
// The interval in s.
static const double ITERATION_PERIOD_S =
    (double)ITERATION_PERIOD_CLOCKS /
    (double)XPAR_TIMER_MOTION_CONTROL_AXI_ACLK;

void motion_compute_init();
struct motion_drive motion_compute_iterate(uint8_t profile,
                                           struct motion_feedback sensors);

#ifdef __cplusplus
}
#endif
