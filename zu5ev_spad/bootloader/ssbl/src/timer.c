#include "xtime_l.h"
#include "lwip/arch.h"

/**
 * Returns the current time in milliseconds,
 * may be the same as sys_jiffies or at least based on it.
 * Don't care for wraparound, this is only used for time diffs.
 * Not implementing this function means you cannot use some modules (e.g. TCP
 * timestamps, internal timeouts for NO_SYS==1).
 */
u32_t sys_now(void) {
  XTime t;
  XTime_GetTime(&t);
  uint64_t msec = (uint64_t)(t / (COUNTS_PER_SECOND / 1000));
  return (uint32_t)msec;
}