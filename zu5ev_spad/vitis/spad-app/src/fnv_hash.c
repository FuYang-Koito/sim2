#include "fnv_hash.h"

uint32_t fnv1A32(const void* data, size_t size) {
  return fnv1A32Update(data, size, 0x811c9dc5);
}

uint32_t fnv1A32Update(const void* data, size_t size,
                       uint32_t checksum_update) {
  const unsigned char* ptr = (const unsigned char*)data;
  for (size_t j = 0; j < size; j++) {
    checksum_update ^= (uint32_t)ptr[j];
    checksum_update *= 0x1000193U;
  }

  return checksum_update;
}
