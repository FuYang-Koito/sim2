#include "number_utilities.h"

#include <assert.h>

int32_t utilS32DownShiftRound(int32_t x, uint8_t shift) {
  assert(shift < 32U);
  if (shift == 0U) {
    return x;
  }
  return (x >> shift) + (((uint32_t)x & ((UINT32_C(1) << shift) - 1U)) +
                                     (1U & ((uint32_t)x >> shift)) >
                                 UINT32_C(1) << (shift - 1U)
                             ? 1
                             : 0);
}
int32_t utilS32SaturatingAdd(int32_t a, int32_t b) {
  int32_t result = (int32_t)((uint32_t)a + (uint32_t)b);
  if (result < 0 && a >= 0 && b >= 0) {
    return INT32_MAX;
  }
  if (result >= 0 && a < 0 && b < 0) {
    return INT32_MIN;
  }
  return result;
}
int64_t utilS64DownShiftRound(int64_t x, uint8_t shift) {
  assert(shift < 64U);
  if (shift == 0U) {
    return x;
  }
  return (x >> shift) + (((uint64_t)x & ((UINT64_C(1) << shift) - 1U)) +
                                     (1U & ((uint64_t)x >> shift)) >
                                 UINT64_C(1) << (shift - 1U)
                             ? 1
                             : 0);
}
uint32_t utilU32DownShiftRound(uint32_t x, uint8_t shift) {
  assert(shift < 32U);
  if (shift == 0U) {
    return x;
  }
  return (x >> shift) +
         ((x & ((UINT32_C(1) << shift) - 1U)) + (1U & (x >> shift)) >
                  UINT32_C(1) << (shift - 1U)
              ? 1U
              : 0U);
}
uint64_t utilU64DownShiftRound(uint64_t x, uint8_t shift) {
  assert(shift < 64U);
  if (shift == 0U) {
    return x;
  }
  return (x >> shift) +
         ((x & ((UINT64_C(1) << shift) - 1U)) + (1U & (x >> shift)) >
                  UINT64_C(1) << (shift - 1U)
              ? 1U
              : 0U);
}

#define DIV_MOD(type)                          \
  ({                                           \
    struct type result = {                     \
        .quot = numerator / denominator,       \
        .mod = numerator % denominator,        \
    };                                         \
    if ((denominator > 0 && result.mod < 0) || \
        (denominator < 0 && result.mod > 0)) { \
      result.quot--;                           \
      result.mod += denominator;               \
    }                                          \
    result;                                    \
  })
struct util_div_s32 utilS32DivMod(int32_t numerator, int32_t denominator) {
  return DIV_MOD(util_div_s32);
}
struct util_div_s64 utilS64DivMod(int64_t numerator, int64_t denominator) {
  return DIV_MOD(util_div_s64);
}
#undef DIV_MOD

uint16_t utilLoad8Beu16(const void* ptr) {
  const unsigned char* bytes = ptr;
  return (uint16_t)bytes[0] << 8 | bytes[1];
}
uint32_t utilLoad8Beu32(const void* ptr) {
  const unsigned char* bytes = ptr;
  return (uint32_t)bytes[0] << 24 | (uint32_t)bytes[1] << 16 |
         (uint32_t)bytes[2] << 8 | bytes[3];
}
uint64_t utilLoad8Beu64(const void* ptr) {
  const unsigned char* bytes = ptr;
  return (uint64_t)bytes[0] << 56 | (uint64_t)bytes[1] << 48 |
         (uint64_t)bytes[2] << 40 | (uint64_t)bytes[3] << 32 |
         (uint64_t)bytes[4] << 24 | (uint64_t)bytes[5] << 16 |
         (uint64_t)bytes[6] << 8 | bytes[7];
}
int64_t utilLoad8Bes64(const void* ptr) { return (int64_t)utilLoad8Beu64(ptr); }
void utilStore8Beu16(uint16_t value, void* ptr) {
  unsigned char* bytes = ptr;
  bytes[0] = (unsigned char)(value >> 8);
  bytes[1] = (unsigned char)value;
}
void utilStore8Beu32(uint32_t value, void* ptr) {
  unsigned char* bytes = ptr;
  bytes[0] = (unsigned char)(value >> 24);
  bytes[1] = (unsigned char)(value >> 16);
  bytes[2] = (unsigned char)(value >> 8);
  bytes[3] = (unsigned char)value;
}
void utilStore8Beu64(uint64_t value, void* ptr) {
  unsigned char* bytes = ptr;
  bytes[0] = (unsigned char)(value >> 56);
  bytes[1] = (unsigned char)(value >> 48);
  bytes[2] = (unsigned char)(value >> 40);
  bytes[3] = (unsigned char)(value >> 32);
  bytes[4] = (unsigned char)(value >> 24);
  bytes[5] = (unsigned char)(value >> 16);
  bytes[6] = (unsigned char)(value >> 8);
  bytes[7] = (unsigned char)value;
}

struct util_s_128 utilS64WideningMul(int64_t a, int64_t b) {
  // The compiler doesn't have int128.  So we expand the multiplication.  The
  // code is from figure 8-2 in Hacker's Delight.
  uint64_t u0 = (uint32_t)a;
  int64_t u1 = a >> 32;
  uint64_t v0 = (uint32_t)b;
  int64_t v1 = b >> 32;
  uint64_t w0 = u0 * v0;
  int64_t t = (u1 * (int64_t)v0) + (int64_t)(w0 >> 32);
  int64_t w1 = (uint32_t)t;
  int64_t w2 = t >> 32;
  w1 = ((int64_t)u0 * v1) + w1;
  return (struct util_s_128){.low = (uint64_t)a * (uint64_t)b,
                             .high = (u1 * v1) + w2 + (w1 >> 32)};
}

#define CLAMP_DEF(name, type)                 \
  type name(type x, type min, type max) {     \
    assert(min <= max);                       \
    return x < min ? min : x > max ? max : x; \
  }
CLAMP_DEF(utilS32Clamp, int32_t)
CLAMP_DEF(utilS8Clamp, int8_t)
#undef CLAMP_DEF
