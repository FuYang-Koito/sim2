#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

void randomSetup(uint32_t seed);
uint32_t randomUint32(void);
/// Return a random uint32_t in the range from [0, limit)
uint32_t randomUint32Less(uint32_t limit);

#ifdef __cplusplus
}
#endif
