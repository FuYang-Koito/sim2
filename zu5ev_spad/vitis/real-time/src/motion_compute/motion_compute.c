#include "motion_compute_internal.h"
typedef struct {
  // For scaling the time used for interpolating the trajectory.  Proportional
  // to the entire cycle.  Nominally 0x8000'0000.
  uint32_t scale_time;
  // For scaling the speed command. Proportional to the entire cycle.  Nominally
  // 1.0.
  float scale_speed;
} time_factors_t;

typedef struct {
  // The nanosecond part of the wall clock when the trajectory started.
  uint32_t wall_clock_ns_start;
  loop_state_t loop_state;
  uint32_t iteration_counter;
  enum {
    STATE_BEFORE_Z,
    STATE_START_RAMP,
    STATE_DOWN_RAMP,
    STATE_UP_RAMP,
  } state;
} state_t;
static state_t state_single;

// Half the period of the fixed-amplitude drive before Z is found in s.
static const uint32_t BEFORE_Z_HALF_PERIOD_CYCLES =
    (uint32_t)(125.0e-3 / ITERATION_PERIOD_S);
// Its amplitude.
static const int16_t BEFORE_Z_AMPLITUDE_COUNTS =
    (int16_t)(630.0e-3 / DRIVE_INCREMENT_V);

// This function finds how to scale the trajectory in time.
static time_factors_t cycle_scale(const state_t* state,
                                  const plan_entirety_t* plan_entirety) {
  // The extra duration in the previous cycle as a fraction of the nominal
  // duration.  In s.31.
  int32_t extra =
      (int32_t)(((plan_entirety->inverse_total_duration *
                  state->wall_clock_ns_start) +
                 (state->state == STATE_DOWN_RAMP ? 0x8000000000000000U
                                                  : 0U)) >>
                32);
  // The number is clamped to prevent the new duration from being off too much.
  extra = extra <= -0x10000000 ? -0x10000000 : extra;
  extra = extra >= 0x10000000 ? 0x10000000 : extra;
  // The extra duration in the previous cycle is removed from the duration of
  // the new half cycle.  The new half cycle should end at the exact fraction of
  // the second unless the extra part has been clamped or the clock changes.
  return (time_factors_t){.scale_time = 0x80000000U - extra,
                          .scale_speed = 1.0F - (0x1.0p-31F * (float)extra)};
}

// This function finds the drive at the start.  The output is a square wave with
// a fixed amplitude and frequency.
static plan_instataneous_t iter_before_z(state_t* state,
                                         struct motion_feedback sensors) {
  static const loop_config_t loop_config = {};
  int16_t voltage = BEFORE_Z_AMPLITUDE_COUNTS;
  if (state->iteration_counter >= BEFORE_Z_HALF_PERIOD_CYCLES) {
    voltage = (int16_t)-voltage;
  }
  // The constant speed state is only entered when an entire open-loop period
  // completes.  This ensures that the position is near the starting target
  // position.  When the position error is too large, the output saturates.  It
  // causes overshoot.  The mirror may hit the frame.
  if (state->iteration_counter >= 2U * BEFORE_Z_HALF_PERIOD_CYCLES) {
    state->iteration_counter = 0;
    if (sensors.z_found) {
      state->state = STATE_START_RAMP;
    }
  }
  return (plan_instataneous_t){.voltage = voltage, .config = &loop_config};
}

// The first ramp after Z is acquired does not start from a fixed place.  Only
// the speed term is active.  This way, the output does not saturate.  This way,
// there is not too much overshoot.
static plan_instataneous_t plan_start_ramp(
    const plan_entirety_t* plan_entirety) {
  static const loop_config_t loop_config =
      LOOP_CONFIG(0.0, GAIN_LARGE_SPEED_V_S_DEG);
  return (plan_instataneous_t){
      .speed = plan_entirety->start_speed,
      .config = &loop_config,
  };
}

struct motion_drive motion_compute_iterate(uint8_t profile,
                                           struct motion_feedback sensors) {
  if (profile == 0U) {
    return (struct motion_drive){};
  }

  const plan_entirety_t* plan_entirety = motion_compute_plan_entirety(profile);

  if (state_single.iteration_counter == 0U) {
    state_single.wall_clock_ns_start = sensors.wall_clock_ns;
  }
  if (state_single.iteration_counter < UINT32_MAX) {
    state_single.iteration_counter++;
  }

  plan_instataneous_t plan_instantaneous;
  switch (state_single.state) {
    default:
      state_single.wall_clock_ns_start = 0;
      plan_instantaneous = iter_before_z(&state_single, sensors);
      break;
    case STATE_START_RAMP:
      state_single.wall_clock_ns_start = 0;
      plan_instantaneous = plan_start_ramp(plan_entirety);
      // The first ramp does not start from a fixed place.  The actual position
      // instead of time is used to find out when it ends.
      if (sensors.position >= plan_entirety->start_position) {
        state_single.iteration_counter = plan_entirety->start_cycle_count;
        state_single.state = STATE_UP_RAMP;
      }
      break;
    case STATE_UP_RAMP:
    case STATE_DOWN_RAMP: {
      const auto scale = cycle_scale(&state_single, plan_entirety);
      plan_instantaneous = motion_compute_interpolate_plan(
          plan_entirety,
          (uint64_t)(0x1.0p31 / 0x1.0p-32 * ITERATION_PERIOD_S) *
              state_single.iteration_counter / scale.scale_time,
          state_single.state == STATE_DOWN_RAMP);
      plan_instantaneous.speed /= scale.scale_speed;
      if (plan_instantaneous.done) {
        state_single.iteration_counter = 0;
        state_single.state = state_single.state == STATE_DOWN_RAMP
                                 ? STATE_UP_RAMP
                                 : STATE_DOWN_RAMP;
      }
      break;
    }
  }

  return motion_compute_loop_iteration(&state_single.loop_state,
                                       plan_instantaneous, sensors.position,
                                       sensors.speed);
}

void motion_compute_init() { state_single = (state_t){}; }
