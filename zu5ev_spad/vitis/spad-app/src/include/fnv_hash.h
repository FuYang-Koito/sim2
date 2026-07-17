#pragma once
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

extern uint32_t fnv1A32(const void* data, size_t size);

extern uint32_t fnv1A32Update(const void* data, size_t size,
                              uint32_t checksum_update);

#ifdef __cplusplus
}
#endif
