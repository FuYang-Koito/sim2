#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// The remainder part is called mod instead of rem like the standard.  This is
// to remind people that its sign follows that of the denominator.
struct util_div_s32 {
  int32_t quot, mod;
#ifdef __cplusplus
  bool operator==(const util_div_s32&) const = default;
#endif
};
struct util_div_s64 {
  int64_t quot, mod;
#ifdef __cplusplus
  bool operator==(const util_div_s64&) const = default;
#endif
};
struct util_s_128 {
  uint64_t low;
  int64_t high;
#ifdef __cplusplus
  bool operator==(const util_s_128&) const = default;
#endif
};

extern int32_t utilS32DownShiftRound(int32_t x, uint8_t shift);
extern int32_t utilS32SaturatingAdd(int32_t a, int32_t b);
extern int64_t utilS64DownShiftRound(int64_t x, uint8_t shift);
extern uint32_t utilU32DownShiftRound(uint32_t x, uint8_t shift);
extern uint64_t utilU64DownShiftRound(uint64_t x, uint8_t shift);

// Divide and mod.  The quotient rounds toward negative infinity if the
// denominator is positive or positive infinity if the denominator is negative.
// The remainder takes the sign of the denominator.
extern struct util_div_s32 utilS32DivMod(int32_t numerator,
                                         int32_t denominator);
extern struct util_div_s64 utilS64DivMod(int64_t numerator,
                                         int64_t denominator);

// The libc from Vitis does not have the load and store functions as of version
// 2025.2.
extern int64_t utilLoad8Bes64(const void* ptr);
extern uint16_t utilLoad8Beu16(const void* ptr);
extern uint32_t utilLoad8Beu32(const void* ptr);
extern uint64_t utilLoad8Beu64(const void* ptr);
extern void utilStore8Beu16(uint16_t value, void* ptr);
extern void utilStore8Beu32(uint32_t value, void* ptr);
extern void utilStore8Beu64(uint64_t value, void* ptr);

// Compute 127 bits of product of 2 64b integers.
extern struct util_s_128 utilS64WideningMul(int64_t a, int64_t b);

// The application is responsible for guaranteeing that min be less than or
// equal to max.
extern int32_t utilS32Clamp(int32_t x, int32_t min, int32_t max);
extern int8_t utilS8Clamp(int8_t x, int8_t min, int8_t max);

#ifdef __cplusplus
}
#endif
