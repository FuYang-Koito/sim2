// This file contains the profiles that the trajectory of the mirror should
// follow.

#include <math.h>

#include "motion_compute_internal.h"

// --- Tunable inputs for the gain_sim host tool ---------------------------
// Each parameter defaults to its production value, so an ordinary build (which
// defines none of these) compiles byte-for-byte identical firmware.  The
// gain_sim tool recompiles this file with build/sim_params.h force-included to
// override selected values for a single simulation run.  Only the constant-
// speed profiles (PLAN_20_FPS, PLAN_10_FPS and their 120-degree variants) are
// parameterised here.
#ifndef SIMPARAM_KP_MULT
#define SIMPARAM_KP_MULT 0.1
#endif
#ifndef SIMPARAM_SPEED_MULT
#define SIMPARAM_SPEED_MULT 0.315
#endif
#ifndef SIMPARAM_BOUNCE_START_100_DEG
#define SIMPARAM_BOUNCE_START_100_DEG 22.0
#endif
#ifndef SIMPARAM_BOUNCE_START_120_DEG
#define SIMPARAM_BOUNCE_START_120_DEG 26.5
#endif
#ifndef SIMPARAM_P20_HALF_BOUNCE_S
#define SIMPARAM_P20_HALF_BOUNCE_S 6.3e-3
#endif
#ifndef SIMPARAM_P20_ENTIRE_S
#define SIMPARAM_P20_ENTIRE_S 50.0e-3
#endif
#ifndef SIMPARAM_P10_HALF_BOUNCE_S
#define SIMPARAM_P10_HALF_BOUNCE_S 8.0e-3
#endif
#ifndef SIMPARAM_P10_ENTIRE_S
#define SIMPARAM_P10_ENTIRE_S 100.0e-3
#endif
#ifndef SIMPARAM_P20_120_HALF_BOUNCE_S
#define SIMPARAM_P20_120_HALF_BOUNCE_S 6.3e-3
#endif
#ifndef SIMPARAM_P20_120_ENTIRE_S
#define SIMPARAM_P20_120_ENTIRE_S 50.0e-3
#endif
#ifndef SIMPARAM_P10_120_HALF_BOUNCE_S
#define SIMPARAM_P10_120_HALF_BOUNCE_S 12.6e-3
#endif
#ifndef SIMPARAM_P10_120_ENTIRE_S
#define SIMPARAM_P10_120_ENTIRE_S 100.0e-3
#endif
// -------------------------------------------------------------------------

// For when the trajectory has a constant speed except for the bouncing part.
// The trajectory consists of a constant speed portion that covers most of the
// travel.  After it completes, a constant jerk portion brings the target speed
// to 0.  Then a constant jerk portion with a jerk in the opposite direction
// from that of the previous constant jerk portion brings the target speed to
// the opposite of that in the previous constant portion.
#define DEFINE_PLAN_CONSTANT(name, HALF_BOUNCE_DURATION_S, ENTIRE_DURATION_S,  \
                             BOUNCE_START)                                     \
  /* The duration of a single constant jerk portion of the trajectory in       \
   * interrupt cycles. */                                                      \
  static const uint32_t name##_HALF_BOUNCE_DURATION =                          \
      (uint32_t)((HALF_BOUNCE_DURATION_S) / TIME_UNIT_S);                      \
  /* The duration of the straight portion of the trajectory in interrupt       \
   * cycles. */                                                                \
  static const uint32_t name##_CONSTANT_DURATION =                             \
      (uint32_t)((ENTIRE_DURATION_S) / TIME_UNIT_S) -                          \
      (2 * name##_HALF_BOUNCE_DURATION);                                       \
  static const double name##_CONSTANT_SPEED =                                  \
      2.0 * (BOUNCE_START) / name##_CONSTANT_DURATION;                         \
  static const double name##_TOP =                                             \
      (BOUNCE_START) +                                                         \
      (2.0 / 3.0 * name##_CONSTANT_SPEED * name##_HALF_BOUNCE_DURATION);       \
  static const plan_entirety_t name = {                                        \
      /* Mechanical wants the constant speed profile to consume only 500 mW on \
         average.  It involves making the actual trajectory loosely follow the \
         target.  The feedback coefficients are less than for the changing     \
         speed profile. */                                                     \
      .loop_config = LOOP_CONFIG(SIMPARAM_KP_MULT * GAIN_LARGE_POSITION_KP_V_DEG, \
                                 SIMPARAM_SPEED_MULT * GAIN_LARGE_SPEED_V_S_DEG), \
      .start_cycle_count = (uint32_t)(TIME_UNIT_S / ITERATION_PERIOD_S *       \
                                      (name##_HALF_BOUNCE_DURATION +           \
                                       name##_CONSTANT_DURATION)),             \
      .start_speed =                                                           \
          (float)(ITERATION_PERIOD_S / TIME_UNIT_S * name##_CONSTANT_SPEED),   \
      .inverse_total_duration =                                                \
          (uint64_t)(0x1.0p63 / 1.0e9 / (ENTIRE_DURATION_S)),                  \
      .start_position = (int32_t)(BOUNCE_START),                               \
      .total_duration =                                                        \
          name##_CONSTANT_DURATION + (2U * name##_HALF_BOUNCE_DURATION),       \
      .endpoints =                                                             \
          {                                                                    \
              {.time = 0,                                                      \
               .inverse_duration = 1.0 / name##_HALF_BOUNCE_DURATION,          \
               .position = -name##_TOP,                                        \
               .speed = 0.0},                                                  \
              {.time = name##_HALF_BOUNCE_DURATION,                            \
               .inverse_duration = 1.0 / name##_CONSTANT_DURATION,             \
               .position = -(BOUNCE_START),                                    \
               .speed = name##_CONSTANT_SPEED},                                \
              {.time = name##_HALF_BOUNCE_DURATION + name##_CONSTANT_DURATION, \
               .inverse_duration = 1.0 / name##_HALF_BOUNCE_DURATION,          \
               .position = (BOUNCE_START),                                     \
               .speed = name##_CONSTANT_SPEED},                                \
              {.final = true,                                                  \
               .time = (2U * name##_HALF_BOUNCE_DURATION) +                    \
                       name##_CONSTANT_DURATION,                               \
               .inverse_duration = NAN,                                        \
               .position = name##_TOP,                                         \
               .speed = 0.0},                                                  \
          },                                                                   \
  }

// The unit of time used here is 2⁻³² s.
static const double TIME_UNIT_S = 0x1.0p-32;

// The bottom of the bouncing portion of the trajectory in encoder counts.  It
// is measured from 0 to the top or bottom of the straight portion.  There are 2
// versions of the hardware.  The range of the travel is different
static const double BOUNCE_START_100_DEGREES =
    ENCODER_RESOLUTION_COUNT_DEG * SIMPARAM_BOUNCE_START_100_DEG;
static const double BOUNCE_START_120_DEGREES =
    ENCODER_RESOLUTION_COUNT_DEG * SIMPARAM_BOUNCE_START_120_DEG;

DEFINE_PLAN_CONSTANT(PLAN_20_FPS, SIMPARAM_P20_HALF_BOUNCE_S,
                     SIMPARAM_P20_ENTIRE_S, BOUNCE_START_100_DEGREES);

DEFINE_PLAN_CONSTANT(PLAN_10_FPS, SIMPARAM_P10_HALF_BOUNCE_S,
                     SIMPARAM_P10_ENTIRE_S, BOUNCE_START_100_DEGREES);

DEFINE_PLAN_CONSTANT(PLAN_20_FPS_120_DEGREES, SIMPARAM_P20_120_HALF_BOUNCE_S,
                     SIMPARAM_P20_120_ENTIRE_S, BOUNCE_START_120_DEGREES);

// The half bounce is twice that of the 20 FPS version, so the constant speed
// and the bounce trajectory match those of the 20 FPS version.  The bounce了
// rides the magnet bumpers the same way.  The constant speed profiles follow
// the target loosely, so the coil cannot make up for a bounce that turns
// farther from the bumpers.
DEFINE_PLAN_CONSTANT(PLAN_10_FPS_120_DEGREES, SIMPARAM_P10_120_HALF_BOUNCE_S,
                     SIMPARAM_P10_120_ENTIRE_S, BOUNCE_START_120_DEGREES);

// The parts at the ends are similar to the case above.  The part of the
// trajectory between the ends is divided into 9 parts.  The 1st, 5th, and 9th
// parts have a constant speed.  The 5th part is slower than the 1st and 9th
// parts.  This is because the center of the field of view is more important.
// Between every 2 parts with a constant speed, there are 3 parts of
// transitioning.  They are limited by jerk, acceleration, and jerk.  The
// durations of the parts are configured here.
static const uint32_t
    PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION =
        (uint32_t)(4.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION =
        (uint32_t)(5.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION =
        (uint32_t)(6.3e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION =
        (uint32_t)(20.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_TOTAL_DURATION = (uint32_t)(100.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION =
        (PLAN_10_FPS_SLOW_CENTER_TOTAL_DURATION -
         (4U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION)) /
        2U;
// The travel from the center to the end of the slow constant-speed part.  The
// entire part is twice this number.
static const int32_t PLAN_10_FPS_SLOW_CENTER_SLOW_TOP =
    (int32_t)(ENCODER_RESOLUTION_COUNT_DEG * 7.5);
// The speed in the slow constant-speed part.
static const double PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW =
    (double)PLAN_10_FPS_SLOW_CENTER_SLOW_TOP /
    PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION;
// The speed in the fast constant-speed part.
static const double PLAN_10_FPS_SLOW_CENTER_SPEED_FAST =
    (BOUNCE_START_100_DEGREES -
     (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
      PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION +
      0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW) /
    (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
     0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION);
// The speeds at the boundaries.
static const double
    PLAN_10_FPS_SLOW_CENTER_SPEED_2 =
        ((0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
             PLAN_10_FPS_SLOW_CENTER_SPEED_FAST +
         0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION *
             PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW) /
        (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
         PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION),
    PLAN_10_FPS_SLOW_CENTER_SPEED_3 =
        (0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION *
             PLAN_10_FPS_SLOW_CENTER_SPEED_FAST +
         (0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
             PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW) /
        (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
         PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION);
// The positions at the boundaries of the parts.
static const double
    PLAN_10_FPS_SLOW_CENTER_POSITION_1 =
        ((PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_SPEED_FAST) +
        ((PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION +
          0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW),
    PLAN_10_FPS_SLOW_CENTER_POSITION_2 =
        ((0.5 * PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION +
          PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION / 6.0 /
              (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
               PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
              PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) *
         (PLAN_10_FPS_SLOW_CENTER_SPEED_FAST -
          PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW)) +
        ((PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION +
          PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW),
    PLAN_10_FPS_SLOW_CENTER_TOP =
        BOUNCE_START_100_DEGREES +
        (2.0 / 3.0 * PLAN_10_FPS_SLOW_CENTER_SPEED_FAST *
         PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION),
    PLAN_10_FPS_SLOW_CENTER_POSITION_3 =
        (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION / 6.0 /
         (PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION *
         (PLAN_10_FPS_SLOW_CENTER_SPEED_FAST -
          PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW)) +
        ((PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW);
static const plan_entirety_t PLAN_10_FPS_SLOW_CENTER = {
    .loop_config =
        LOOP_CONFIG(GAIN_LARGE_POSITION_KP_V_DEG, GAIN_LARGE_SPEED_V_S_DEG),
    .start_cycle_count =
        (uint32_t)(TIME_UNIT_S / ITERATION_PERIOD_S *
                   (PLAN_10_FPS_SLOW_CENTER_TOTAL_DURATION -
                    PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION)),
    .start_speed = (float)(ITERATION_PERIOD_S / TIME_UNIT_S *
                           PLAN_10_FPS_SLOW_CENTER_SPEED_FAST),
    .inverse_total_duration = (uint64_t)(0x1.0p63 / 100.0e6),
    .start_position = (int32_t)BOUNCE_START_100_DEGREES,
    .total_duration = PLAN_10_FPS_SLOW_CENTER_TOTAL_DURATION,
    .endpoints =
        {
            {.time = 0,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_TOP,
             .speed = 0.0},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION,
             .position = -BOUNCE_START_100_DEGREES,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_FAST},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_POSITION_1,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_FAST},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_POSITION_2,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_2},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_POSITION_3,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_3},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION,
             .inverse_duration =
                 0.5 / PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_SLOW_TOP,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_SLOW_TOP,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_SLOW},
            {.time = PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                     (3U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_POSITION_3,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_3},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                 PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                 (3U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_POSITION_2,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_2},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                 PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION +
                 (4U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_POSITION_1,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_FAST},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION +
                 (2U * PLAN_10_FPS_SLOW_CENTER_CONST_FAST_DURATION) +
                 (4U * PLAN_10_FPS_SLOW_CENTER_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_HALF_BOUNCE_DURATION,
             .position = BOUNCE_START_100_DEGREES,
             .speed = PLAN_10_FPS_SLOW_CENTER_SPEED_FAST},
            {.final = true,
             .time = PLAN_10_FPS_SLOW_CENTER_TOTAL_DURATION,
             .inverse_duration = NAN,
             .position = PLAN_10_FPS_SLOW_CENTER_TOP,
             .speed = 0.0},
        },
};

// The same trajectory shape as PLAN_10_FPS_SLOW_CENTER but for the hardware
// that travels 120 degrees.  The half bounce is longer than for the 100 degree
// version.  The bounce needs to be long enough that the magnet bumpers supply
// most of the reversal torque.  With a shorter bounce, the trajectory turns
// farther from the bumpers, the coil has to supply the missing torque, and the
// output saturates.  The mirror then cannot follow the plan.  The slow part in
// the center is shorter in time than for the 100 degree version so that the
// speed in the fast part does not need to be much higher than for the 100
// degree version.
static const uint32_t
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION =
        (uint32_t)(4.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION =
        (uint32_t)(5.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION =
        (uint32_t)(8.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION =
        (uint32_t)(15.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOTAL_DURATION = (uint32_t)(100.0e-3 / TIME_UNIT_S),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION =
        (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOTAL_DURATION -
         (4U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) -
         (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION)) /
        2U;
// The travel from the center to the end of the slow constant-speed part.  The
// entire part is twice this number.
static const int32_t PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SLOW_TOP =
    (int32_t)(ENCODER_RESOLUTION_COUNT_DEG * 7.5);
// The speed in the slow constant-speed part.
static const double PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW =
    (double)PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SLOW_TOP /
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION;
// The speed in the fast constant-speed part.
static const double PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST =
    (BOUNCE_START_120_DEGREES -
     (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
      PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION +
      0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW) /
    (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
     0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION);
// The speeds at the boundaries.
static const double
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_2 =
        ((0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
             PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST +
         0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION *
             PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW) /
        (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_3 =
        (0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION *
             PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST +
         (0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
             PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW) /
        (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION);
// The positions at the boundaries of the parts.
static const double
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_1 =
        ((PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST) +
        ((PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION +
          0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_2 =
        ((0.5 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION / 6.0 /
              (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
               PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
              PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) *
         (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST -
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW)) +
        ((PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOP =
        BOUNCE_START_120_DEGREES +
        (2.0 / 3.0 * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION),
    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_3 =
        (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION / 6.0 /
         (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION *
         (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST -
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW)) +
        ((PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
          PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION) *
         PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW);
static const plan_entirety_t PLAN_10_FPS_SLOW_CENTER_120_DEGREES = {
    .loop_config =
        LOOP_CONFIG(GAIN_LARGE_POSITION_KP_V_DEG, GAIN_LARGE_SPEED_V_S_DEG),
    .start_cycle_count =
        (uint32_t)(TIME_UNIT_S / ITERATION_PERIOD_S *
                   (PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOTAL_DURATION -
                    PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION)),
    .start_speed = (float)(ITERATION_PERIOD_S / TIME_UNIT_S *
                           PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST),
    .inverse_total_duration = (uint64_t)(0x1.0p63 / 100.0e6),
    .start_position = (int32_t)BOUNCE_START_120_DEGREES,
    .total_duration = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOTAL_DURATION,
    .endpoints =
        {
            {.time = 0,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOP,
             .speed = 0.0},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION,
             .position = -BOUNCE_START_120_DEGREES,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_1,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_2,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_2},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION,
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_3,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_3},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION,
             .inverse_duration =
                 0.5 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION,
             .position = -PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SLOW_TOP,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SLOW_TOP,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_SLOW},
            {.time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                     (3U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                     PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION +
                     (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_3,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_3},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                 PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                 (3U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_2,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_2},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                 PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION +
                 (4U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION,
             .position = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_POSITION_1,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST},
            {.time =
                 PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION +
                 (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_FAST_DURATION) +
                 (4U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_JERK_DURATION) +
                 (2U *
                  PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TRANSITION_ACCELERATION_DURATION) +
                 (2U * PLAN_10_FPS_SLOW_CENTER_120_DEGREES_CONST_SLOW_HALF_DURATION),
             .inverse_duration =
                 1.0 / PLAN_10_FPS_SLOW_CENTER_120_DEGREES_HALF_BOUNCE_DURATION,
             .position = BOUNCE_START_120_DEGREES,
             .speed = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_SPEED_FAST},
            {.final = true,
             .time = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOTAL_DURATION,
             .inverse_duration = NAN,
             .position = PLAN_10_FPS_SLOW_CENTER_120_DEGREES_TOP,
             .speed = 0.0},
        },
};

const plan_entirety_t* motion_compute_plan_entirety(uint8_t profile) {
  switch (profile) {
    default:
      return &PLAN_20_FPS;
    case 2U:
      return &PLAN_10_FPS_SLOW_CENTER;
    case 3U:
      return &PLAN_10_FPS;
    case 4U:
      return &PLAN_20_FPS_120_DEGREES;
    case 5U:
      return &PLAN_10_FPS_120_DEGREES;
    case 6U:
      return &PLAN_10_FPS_SLOW_CENTER_120_DEGREES;
  }
}
