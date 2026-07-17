// This file contains the feedback loop.

#include <math.h>

#include "motion_compute_internal.h"

// The libc provided by Vivado 2022.1 is too old.
#if __STDC_VERSION__ < 202311L
static float fminimum_magf(float x, float y) {
  float absx = fabsf(x), absy = fabsf(y);
  return isless(absx, absy)                ? x
         : isless(absy, absx) || isnanf(y) ? y
         : isnanf(x) || signbit(x)         ? x
                                           : y;
}
#endif

static float apply_limit(float x, float limit) {
  return fminimum_magf(x, copysignf(limit, x));
}

struct motion_drive motion_compute_loop_iteration(loop_state_t* state,
                                                  plan_instataneous_t plan,
                                                  int32_t actual_position,
                                                  float actual_speed) {
  const float position_term =
      plan.config->gain_position_p * (float)(plan.position - actual_position);
  const float speed_term =
      plan.config->gain_speed_p * (plan.speed - actual_speed);
  const float unfiltered = position_term + speed_term;

  // Filter.  Implemented in transposed direct form 2.
  const float filtered = unfiltered + state->filter_s1;
  state->filter_s1 = state->filter_s2 +
                     (plan.config->output_filter.b1 * unfiltered) -
                     (plan.config->output_filter.a1 * filtered);
  state->filter_s2 = (plan.config->output_filter.b2 * unfiltered) -
                     (plan.config->output_filter.a2 * filtered);

  const float unlimited = plan.voltage + filtered;
  const float limited = apply_limit(unlimited, OUTPUT_LIMIT);

  if (isnanf(limited)) {
    return (struct motion_drive){.error = true};
  }

  return (struct motion_drive){.output = (int16_t)lrintf(limited),
                               .target_position = plan.position,
                               .target_speed = plan.speed};
}

// This function finds the planned trajectory given the endpoints of the segment
// and the time since the start of the segment.
static plan_instataneous_t interpolatePlanSegment(
    int32_t since_start, int32_t duration, double inverse_duration,
    double start_position, double end_position, double start_speed,
    double end_speed) {
  // For converting the speed from per 2⁻³² s to per iteration period.
  double SPEED_SCALE = ITERATION_PERIOD_S / 0x1.0p-32;
  // From -duration to duration.
  double unnormalized_time = (2 * since_start) - duration;
  // From -1 to 1.
  double normalized_time = inverse_duration * unnormalized_time;

  return (plan_instataneous_t){
      .position = (int32_t)lrint(
          (-0.125 * (start_speed + end_speed) * unnormalized_time *
               ((1.0 + normalized_time) * (1.0 - normalized_time)) +
           (double)(since_start - duration) * (double)since_start *
               ((end_speed - start_speed) * 0.5 * inverse_duration)) +
          (0.5 * (start_position + end_position) +
           normalized_time * (end_position - start_position) *
               (0.5 +
                (1.0 + normalized_time) * (1.0 - normalized_time) * 0.25))),
      .speed = (float)(((start_speed + end_speed) *
                        (0.5 * SPEED_SCALE - (1.0 + normalized_time) *
                                                 (1.0 - normalized_time) *
                                                 (0.75 * SPEED_SCALE))) +
                       ((end_speed - start_speed) * (0.5 * SPEED_SCALE) *
                        normalized_time) +
                       ((end_position - start_position) *
                        ((1.0 + normalized_time) * (1.0 - normalized_time)) *
                        (1.5 * SPEED_SCALE) * inverse_duration)),
  };
}

plan_instataneous_t motion_compute_interpolate_plan(
    const plan_entirety_t* entirety, uint32_t time, bool invert) {
  // Find the plan not considering the direction.
  plan_instataneous_t single_direction;
  bool done;
  for (const plan_endpoint_t* point = &entirety->endpoints[0U];; point++) {
    if (time < point[1U].time || point[1U].final) {
      done = point[1U].final && time >= point[1U].time;
      single_direction = interpolatePlanSegment(
          (int32_t)(time - point->time),
          (int32_t)(point[1U].time - point->time), point->inverse_duration,
          point->position, point[1U].position, point->speed, point[1U].speed);
      break;
    }
  }
  // Apply the direction.
  return (plan_instataneous_t){
      .position =
          invert ? -single_direction.position : single_direction.position,
      .speed = invert ? -single_direction.speed : single_direction.speed,
      .config = &entirety->loop_config,
      .done = done};
}
