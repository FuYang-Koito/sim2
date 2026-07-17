#include <lwip/sys.h>
#include <xtime_l.h>

u32_t sys_now(void)
{
  XTime t;
  XTime_GetTime(&t);
  uint64_t msec = (uint64_t)t / (COUNTS_PER_SECOND / 1000);
  return (uint32_t)msec;
}
