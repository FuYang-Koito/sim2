#include <assert.h>

#include "firmware_time.h"
#include "number_utilities.h"

struct time_point_t timeAddMod(struct time_point_t start,
                               struct time_duration_t duration) {
  start.s += duration.s;
  start.ns += duration.ns;
  if (start.ns >= 1000000000) {
    start.s++;
    start.ns -= 1000000000;
  }
  assert(start.ns < 1000000000);
  start.s &= 0xffffffffffffU;
  return start;
}

struct time_duration_t timeSubtractMod(struct time_point_t a,
                                       struct time_point_t b) {
  uint64_t difference_s_mod = a.s - b.s - (a.ns < b.ns ? 1U : 0U);
  uint32_t difference_ns =
      a.ns < b.ns ? 1000000000U + a.ns - b.ns : a.ns - b.ns;
  assert(difference_ns < 1000000000U);
  return (struct time_duration_t){
      .s = (int64_t)(difference_s_mod << 16) >> 16,
      .ns = difference_ns,
  };
}

int timeSubtractModCheckedNsS32(struct time_point_t a, struct time_point_t b,
                                int32_t result_limit_low_ns,
                                int32_t result_limit_high_ns,
                                int32_t* difference_ns) {
  assert(result_limit_low_ns <= 0 && result_limit_high_ns >= 0);
  struct time_duration_t intermediate = timeSubtractMod(a, b);
  *difference_ns =
      (int32_t)((1000000000 * intermediate.s) + (int32_t)intermediate.ns);
  auto limit_low = utilS32DivMod(result_limit_low_ns, 1000000000);
  auto limit_high = utilS32DivMod(result_limit_high_ns, 1000000000);
  if (intermediate.s < limit_low.quot ||
      (intermediate.s == limit_low.quot &&
       intermediate.ns < (uint32_t)limit_low.mod)) {
    return -1;
  }
  if (intermediate.s > limit_high.quot ||
      (intermediate.s == limit_high.quot &&
       intermediate.ns > (uint32_t)limit_high.mod)) {
    return 1;
  }
  return 0;
}

int64_t timeSubtractModSaturatingNs(struct time_point_t a,
                                    struct time_point_t b) {
  struct time_duration_t intermediate = timeSubtractMod(a, b);
  if (intermediate.s > INT64_MAX / 1000000000 ||
      (intermediate.s == INT64_MAX / 1000000000 &&
       intermediate.ns > (uint32_t)(INT64_MAX % 1000000000))) {
    return INT64_MAX;
  }
  if (intermediate.s < INT64_MIN / 1000000000 - 1 ||
      (intermediate.s == INT64_MIN / 1000000000 - 1 &&
       intermediate.ns < (uint32_t)(1000000000 + INT64_MIN % 1000000000))) {
    return INT64_MIN;
  }
  return (1000000000 * intermediate.s) + intermediate.ns;
}

struct time_duration_t timeDurationFromNs(int64_t ns) {
  struct util_div_s64 parts = utilS64DivMod(ns, 1000000000);
  return (struct time_duration_t){.s = parts.quot, .ns = (uint32_t)parts.mod};
}

struct time_duration_t timeDurationAdd(struct time_duration_t a,
                                       struct time_duration_t b) {
  // A duration can come from either of these sources.  It can come from
  // measuring time past.  In that case the number should be much less than the
  // range.  Or it can come from subtracting 2 different clocks, for example the
  // PTP clock and the monotonic clock.  Each clock contains at most 2**48
  // seconds, the different should also be much less than the range for a
  // duration.  The application does not accumulate durations that come from the
  // second source.  So the add should not overflow.
  a.s += b.s;
  a.ns += b.ns;
  if (a.ns >= 1000000000) {
    a.s++;
    a.ns -= 1000000000;
  }
  assert(a.ns < 1000000000);
  return a;
}
