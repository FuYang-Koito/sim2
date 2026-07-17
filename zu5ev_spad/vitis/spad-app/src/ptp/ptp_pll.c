#include <assert.h>

#include "number_utilities.h"
#include "ptp_internal.h"

static int32_t saturatingMultiply(int32_t factor, int32_t variable) {
  assert(factor > 0);
  // The negative and positive ranges are symmetric to avoid bias.
  int32_t limit = INT32_MAX / factor;
  return factor * utilS32Clamp(variable, -limit, limit);
}

// Correct the raw duration for the raw clock's frequency error.
static struct time_duration_t durationCorrection(
    int32_t frequency_correction, struct time_duration_t delta_raw) {
  struct util_s_128 from_s =
      utilS64WideningMul(delta_raw.s, frequency_correction);
  // The `frequency_correction' argument is at most 2**31.  The difference is at
  // most 2**47.  The result is at most 2**78.  It fits in 64 bits after the
  // down shift.
  assert(from_s.high <= 0x4000 && from_s.high >= -0x4000);
  // The decimal point for the `frequency_correction' argument is on the right
  // of bit 40.  The 128-bit result needs to be shifted down by 40 bits to get
  // the second part.
  int64_t correction_s =
      (from_s.high * 0x1000000) + (int64_t)(from_s.low >> 40);
  // The bottom 40 bits go to the nanosecond part.  The result is scaled by
  // 2**33 to reduce problems due to rounding twice.  The number needs to be
  // divided by 2**40 because the original format is 24.40.  The result is
  // dividing by 2**7.
  int64_t correction_ns_from_s =
      UINT64_C(1000000000) / UINT64_C(0x80) * (0xffffffffffU & from_s.low);
  // The correction also comes from the nanosecond part in the input.  The
  // decimal point for the `frequency_correction' argument is on the right of
  // bit 40.  The number needs to be shifted down by 40 bits.  It is done in
  // steps of 7 and 33.
  int64_t correction_ns_from_ns = utilS64DownShiftRound(
      ((int64_t)frequency_correction * (int64_t)delta_raw.ns), 7);
  // The 2 parts are at most 0x7735'93ff'ff88'ca6c and 0x3b'9ac9'fe88'ca6c.  The
  // sum does not overflow.
  int32_t correction_ns = (int32_t)utilS64DownShiftRound(
      correction_ns_from_ns + correction_ns_from_s, 33);
  // The 2 parts are at most 999'999'999 and 1'001'953'125.  The sum does not
  // overflow.
  assert(correction_ns >= -1953125 && correction_ns <= 1001953125);
  struct util_div_s32 result_ns =
      utilS32DivMod((int32_t)delta_raw.ns + correction_ns, 1000000000);
  return (struct time_duration_t){
      .s = delta_raw.s + correction_s + result_ns.quot, .ns = result_ns.mod};
}

static void jump(struct ptp_pll_state* state, struct time_point_t real,
                 struct time_point_t receive_raw, struct time_point_t now_raw) {
  int32_t frequency_correction = state->frequency_correction_lifetime != 0U
                                     ? state->frequency_correction_integral
                                     : 0;
  auto new_monotonic = ptpPllOutputMonotonic(state, now_raw);
  auto new_real = timeAddMod(
      real, durationCorrection(frequency_correction,
                               timeSubtractMod(now_raw, receive_raw)));
  *state = (struct ptp_pll_state){
      .last_raw = now_raw,
      .last_monotonic = new_monotonic,
      .last_real = new_real,
      .samples_known = true,
      .frequency_correction_total = frequency_correction,
      .frequency_correction_integral = frequency_correction,
      .frequency_correction_lifetime =
          state->frequency_correction_lifetime != 0U
              ? state->frequency_correction_lifetime - 1U
              : 0U,
  };
}

struct time_point_t ptpPllOutputReal(const struct ptp_pll_state* state,
                                     struct time_point_t raw) {
  return timeAddMod(state->last_real,
                    durationCorrection(state->frequency_correction_total,
                                       timeSubtractMod(raw, state->last_raw)));
}

struct time_point_t ptpPllOutputMonotonic(const struct ptp_pll_state* state,
                                          struct time_point_t raw) {
  return timeAddMod(state->last_monotonic,
                    durationCorrection(state->frequency_correction_total,
                                       timeSubtractMod(raw, state->last_raw)));
}

void ptpPllResetOffset(struct ptp_pll_state* state) {
  state->samples_known = false;
}

void ptpPllUpdate(struct ptp_pll_state* state, struct time_point_t real,
                  struct time_point_t receive_raw, int8_t log_update_interval,
                  struct time_point_t now_raw) {
  // If too long has passed since the sync message, it is ignored.
  int32_t error_ns;
  if (timeSubtractModCheckedNsS32(now_raw, receive_raw, 0, RESPONSE_TIMEOUT_NS,
                                  &error_ns) != 0) {
    return;
  }
  // Calculate the error.
  bool samples_known = state->samples_known;
  if (!samples_known ||
      timeSubtractModCheckedNsS32(real, ptpPllOutputReal(state, receive_raw),
                                  -100000000, 100000000, &error_ns) != 0) {
    // If the error is too large, the clock jumps to the new value.  The limit
    // for the error is 100 ms.
    jump(state, real, receive_raw, now_raw);
    return;
  }
  // The new frequency error takes effect after the current update.  The real
  // time starts from the calculated number.  This is to prevent jumps.
  struct time_duration_t advance_real =
      durationCorrection(state->frequency_correction_total,
                         timeSubtractMod(now_raw, state->last_raw));
  // The frequency error is updated.  The frequency comes from P and I of the
  // time error.  The denominator of the transfer function is
  // <s**2 + kp * s + ki>.  When ki is kp**2 / 3, the result is a Bessel filter.
  // The gain kp is 1.25e-1 / s.  The gain ki is 5e-3 / s**2.  We should
  // probably figure out what numbers to use after we fix other problems.  The
  // numbers for the link delay calculation need to change when the gains
  // change.
  *state = (struct ptp_pll_state){
      .last_raw = now_raw,
      .last_monotonic = timeAddMod(state->last_monotonic, advance_real),
      .last_real = timeAddMod(state->last_real, advance_real),
      .samples_known = true,
      // The correction is in units of 2**-40.  So the factor is multiplied by
      // 2**40.  It gives about 137 / ns.
      .frequency_correction_total =
          utilS32SaturatingAdd(state->frequency_correction_integral,
                               saturatingMultiply(137, error_ns)),
      // The max nominal update interval we support is 4 s.  It multiplied by
      // the I factor is 2.08e-2 / s.  Then it is multiplied by 2**40.  It gives
      // 23 / ns.  Then the number is shifted down to account for the update
      // rate.  When the update interval is a bad number, the fastest update
      // interval supported is used.  It is the most stable.  The fastest update
      // interval supported is 1 ms.
      .frequency_correction_integral = utilS32SaturatingAdd(
          state->frequency_correction_integral,
          utilS32DownShiftRound(
              saturatingMultiply(23, error_ns),
              log_update_interval < -10 || log_update_interval >= 4
                  ? 14U
                  : (uint8_t)(4 - log_update_interval))),
      .frequency_correction_lifetime = 2U,
  };
}
