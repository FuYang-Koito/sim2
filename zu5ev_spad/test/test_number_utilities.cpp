#include <gtest/gtest.h>

#include <array>

#include "number_utilities.h"

using namespace std;

TEST(Utilities, Shift) {
  EXPECT_EQ(INT32_MIN, utilS32DownShiftRound(INT32_MIN, 0));
  EXPECT_EQ(-0x7fff'ffff, utilS32DownShiftRound(-0x7fff'ffff, 0));
  EXPECT_EQ(-0x7fff'fffe, utilS32DownShiftRound(-0x7fff'fffe, 0));
  EXPECT_EQ(-2, utilS32DownShiftRound(-2, 0));
  EXPECT_EQ(-1, utilS32DownShiftRound(-1, 0));
  EXPECT_EQ(0, utilS32DownShiftRound(0, 0));
  EXPECT_EQ(1, utilS32DownShiftRound(1, 0));
  EXPECT_EQ(2, utilS32DownShiftRound(2, 0));
  EXPECT_EQ(0x7fff'fffe, utilS32DownShiftRound(0x7fff'fffe, 0));
  EXPECT_EQ(0x7fff'ffff, utilS32DownShiftRound(0x7fff'ffff, 0));
  EXPECT_EQ(-0x4000'0000, utilS32DownShiftRound(INT32_MIN, 1));
  EXPECT_EQ(-0x4000'0000, utilS32DownShiftRound(-0x7fff'ffff, 1));
  EXPECT_EQ(-0x3fff'ffff, utilS32DownShiftRound(-0x7fff'fffe, 1));
  EXPECT_EQ(-3, utilS32DownShiftRound(-6, 1));
  EXPECT_EQ(-2, utilS32DownShiftRound(-5, 1));
  EXPECT_EQ(-2, utilS32DownShiftRound(-4, 1));
  EXPECT_EQ(-2, utilS32DownShiftRound(-3, 1));
  EXPECT_EQ(-1, utilS32DownShiftRound(-2, 1));
  EXPECT_EQ(0, utilS32DownShiftRound(-1, 1));
  EXPECT_EQ(0, utilS32DownShiftRound(0, 1));
  EXPECT_EQ(0, utilS32DownShiftRound(1, 1));
  EXPECT_EQ(1, utilS32DownShiftRound(2, 1));
  EXPECT_EQ(2, utilS32DownShiftRound(3, 1));
  EXPECT_EQ(2, utilS32DownShiftRound(4, 1));
  EXPECT_EQ(2, utilS32DownShiftRound(5, 1));
  EXPECT_EQ(3, utilS32DownShiftRound(6, 1));
  EXPECT_EQ(0x3fff'ffff, utilS32DownShiftRound(0x7fff'fffe, 1));
  EXPECT_EQ(0x4000'0000, utilS32DownShiftRound(0x7fff'ffff, 1));
  EXPECT_EQ(-2, utilS32DownShiftRound(-6, 2));
  EXPECT_EQ(-1, utilS32DownShiftRound(-5, 2));
  EXPECT_EQ(-1, utilS32DownShiftRound(-4, 2));
  EXPECT_EQ(-1, utilS32DownShiftRound(-3, 2));
  EXPECT_EQ(0, utilS32DownShiftRound(-2, 2));
  EXPECT_EQ(0, utilS32DownShiftRound(-1, 2));
  EXPECT_EQ(0, utilS32DownShiftRound(0, 2));
  EXPECT_EQ(0, utilS32DownShiftRound(1, 2));
  EXPECT_EQ(0, utilS32DownShiftRound(2, 2));
  EXPECT_EQ(1, utilS32DownShiftRound(3, 2));
  EXPECT_EQ(1, utilS32DownShiftRound(4, 2));
  EXPECT_EQ(1, utilS32DownShiftRound(5, 2));
  EXPECT_EQ(2, utilS32DownShiftRound(6, 2));
  EXPECT_EQ(-1, utilS32DownShiftRound(INT32_MIN, 31));
  EXPECT_EQ(-1, utilS32DownShiftRound(-0x7fff'ffff, 31));
  EXPECT_EQ(-1, utilS32DownShiftRound(-0x7fff'fffe, 31));
  EXPECT_EQ(0, utilS32DownShiftRound(-2, 31));
  EXPECT_EQ(0, utilS32DownShiftRound(-1, 31));
  EXPECT_EQ(0, utilS32DownShiftRound(0, 31));
  EXPECT_EQ(0, utilS32DownShiftRound(1, 31));
  EXPECT_EQ(0, utilS32DownShiftRound(2, 31));
  EXPECT_EQ(1, utilS32DownShiftRound(0x7fff'fffe, 31));
  EXPECT_EQ(1, utilS32DownShiftRound(0x7fff'ffff, 31));

  EXPECT_EQ(INT64_MIN, utilS64DownShiftRound(INT64_MIN, 0));
  EXPECT_EQ(-0x7fff'ffff'ffff'ffff,
            utilS64DownShiftRound(-0x7fff'ffff'ffff'ffff, 0));
  EXPECT_EQ(-0x7fff'ffff'ffff'fffe,
            utilS64DownShiftRound(-0x7fff'ffff'ffff'fffe, 0));
  EXPECT_EQ(-2, utilS64DownShiftRound(-2, 0));
  EXPECT_EQ(-1, utilS64DownShiftRound(-1, 0));
  EXPECT_EQ(0, utilS64DownShiftRound(0, 0));
  EXPECT_EQ(1, utilS64DownShiftRound(1, 0));
  EXPECT_EQ(2, utilS64DownShiftRound(2, 0));
  EXPECT_EQ(0x7fff'ffff'ffff'fffe,
            utilS64DownShiftRound(0x7fff'ffff'ffff'fffe, 0));
  EXPECT_EQ(0x7fff'ffff'ffff'ffff,
            utilS64DownShiftRound(0x7fff'ffff'ffff'ffff, 0));
  EXPECT_EQ(-0x4000'0000'0000'0000, utilS64DownShiftRound(INT64_MIN, 1));
  EXPECT_EQ(-0x4000'0000'0000'0000,
            utilS64DownShiftRound(-0x7fff'ffff'ffff'ffff, 1));
  EXPECT_EQ(-0x3fff'ffff'ffff'ffff,
            utilS64DownShiftRound(-0x7fff'ffff'ffff'fffe, 1));
  EXPECT_EQ(-3, utilS64DownShiftRound(-6, 1));
  EXPECT_EQ(-2, utilS64DownShiftRound(-5, 1));
  EXPECT_EQ(-2, utilS64DownShiftRound(-4, 1));
  EXPECT_EQ(-2, utilS64DownShiftRound(-3, 1));
  EXPECT_EQ(-1, utilS64DownShiftRound(-2, 1));
  EXPECT_EQ(0, utilS64DownShiftRound(-1, 1));
  EXPECT_EQ(0, utilS64DownShiftRound(0, 1));
  EXPECT_EQ(0, utilS64DownShiftRound(1, 1));
  EXPECT_EQ(1, utilS64DownShiftRound(2, 1));
  EXPECT_EQ(2, utilS64DownShiftRound(3, 1));
  EXPECT_EQ(2, utilS64DownShiftRound(4, 1));
  EXPECT_EQ(2, utilS64DownShiftRound(5, 1));
  EXPECT_EQ(3, utilS64DownShiftRound(6, 1));
  EXPECT_EQ(0x3fff'ffff'ffff'ffff,
            utilS64DownShiftRound(0x7fff'ffff'ffff'fffe, 1));
  EXPECT_EQ(0x4000'0000'0000'0000,
            utilS64DownShiftRound(0x7fff'ffff'ffff'ffff, 1));
  EXPECT_EQ(-2, utilS64DownShiftRound(-6, 2));
  EXPECT_EQ(-1, utilS64DownShiftRound(-5, 2));
  EXPECT_EQ(-1, utilS64DownShiftRound(-4, 2));
  EXPECT_EQ(-1, utilS64DownShiftRound(-3, 2));
  EXPECT_EQ(0, utilS64DownShiftRound(-2, 2));
  EXPECT_EQ(0, utilS64DownShiftRound(-1, 2));
  EXPECT_EQ(0, utilS64DownShiftRound(0, 2));
  EXPECT_EQ(0, utilS64DownShiftRound(1, 2));
  EXPECT_EQ(0, utilS64DownShiftRound(2, 2));
  EXPECT_EQ(1, utilS64DownShiftRound(3, 2));
  EXPECT_EQ(1, utilS64DownShiftRound(4, 2));
  EXPECT_EQ(1, utilS64DownShiftRound(5, 2));
  EXPECT_EQ(2, utilS64DownShiftRound(6, 2));
  EXPECT_EQ(-1, utilS64DownShiftRound(INT64_MIN, 63));
  EXPECT_EQ(-1, utilS64DownShiftRound(-0x7fff'ffff'ffff'ffff, 63));
  EXPECT_EQ(-1, utilS64DownShiftRound(-0x7fff'ffff'ffff'fffe, 63));
  EXPECT_EQ(0, utilS64DownShiftRound(-2, 63));
  EXPECT_EQ(0, utilS64DownShiftRound(-1, 63));
  EXPECT_EQ(0, utilS64DownShiftRound(0, 63));
  EXPECT_EQ(0, utilS64DownShiftRound(1, 63));
  EXPECT_EQ(0, utilS64DownShiftRound(2, 63));
  EXPECT_EQ(1, utilS64DownShiftRound(0x7fff'ffff'ffff'fffe, 63));
  EXPECT_EQ(1, utilS64DownShiftRound(0x7fff'ffff'ffff'ffff, 63));

  EXPECT_EQ(0, utilU64DownShiftRound(0, 0));
  EXPECT_EQ(1, utilU64DownShiftRound(1, 0));
  EXPECT_EQ(2, utilU64DownShiftRound(2, 0));
  EXPECT_EQ(0xffff'ffff'ffff'fffe,
            utilU64DownShiftRound(0xffff'ffff'ffff'fffe, 0));
  EXPECT_EQ(0xffff'ffff'ffff'ffff,
            utilU64DownShiftRound(0xffff'ffff'ffff'ffff, 0));
  EXPECT_EQ(0, utilU64DownShiftRound(0, 1));
  EXPECT_EQ(0, utilU64DownShiftRound(1, 1));
  EXPECT_EQ(1, utilU64DownShiftRound(2, 1));
  EXPECT_EQ(2, utilU64DownShiftRound(3, 1));
  EXPECT_EQ(2, utilU64DownShiftRound(4, 1));
  EXPECT_EQ(2, utilU64DownShiftRound(5, 1));
  EXPECT_EQ(3, utilU64DownShiftRound(6, 1));
  EXPECT_EQ(0x7fff'ffff'ffff'ffff,
            utilU64DownShiftRound(0xffff'ffff'ffff'fffe, 1));
  EXPECT_EQ(0x8000'0000'0000'0000,
            utilU64DownShiftRound(0xffff'ffff'ffff'ffff, 1));
  EXPECT_EQ(0, utilU64DownShiftRound(0, 2));
  EXPECT_EQ(0, utilU64DownShiftRound(1, 2));
  EXPECT_EQ(0, utilU64DownShiftRound(2, 2));
  EXPECT_EQ(1, utilU64DownShiftRound(3, 2));
  EXPECT_EQ(1, utilU64DownShiftRound(4, 2));
  EXPECT_EQ(1, utilU64DownShiftRound(5, 2));
  EXPECT_EQ(2, utilU64DownShiftRound(6, 2));
  EXPECT_EQ(0, utilU64DownShiftRound(0, 63));
  EXPECT_EQ(0, utilU64DownShiftRound(1, 63));
  EXPECT_EQ(0, utilU64DownShiftRound(2, 63));
  EXPECT_EQ(2, utilU64DownShiftRound(0xffff'ffff'ffff'fffe, 63));
  EXPECT_EQ(2, utilU64DownShiftRound(0xffff'ffff'ffff'ffff, 63));
}

TEST(Utilities, SaturatingAdd) {
  EXPECT_EQ(INT32_MAX, utilS32SaturatingAdd(0x7099e55e, 0x3bcae05c));
  EXPECT_EQ(INT32_MIN, utilS32SaturatingAdd(-0x1b2fcfb7, -0x7a15773d));
  EXPECT_EQ(-0x3ddd5b7, utilS32SaturatingAdd(0xa5ea496, -0xe3c7a4d));
  EXPECT_EQ(-0x492242a2, utilS32SaturatingAdd(-0x95cba6, -0x488c76fc));
}

TEST(Utilities, Mod) {
  EXPECT_EQ((util_div_s32{.quot = 1, .mod = 1}), utilS32DivMod(4, 3));
  EXPECT_EQ((util_div_s32{.quot = -2, .mod = 2}), utilS32DivMod(-4, 3));
  EXPECT_EQ((util_div_s32{.quot = -2, .mod = -2}), utilS32DivMod(4, -3));
  EXPECT_EQ((util_div_s32{.quot = 1, .mod = -1}), utilS32DivMod(-4, -3));
  EXPECT_EQ((util_div_s32{.quot = 2, .mod = 0}), utilS32DivMod(6, 3));
  EXPECT_EQ((util_div_s32{.quot = -2, .mod = 0}), utilS32DivMod(-6, 3));
  EXPECT_EQ((util_div_s32{.quot = -2, .mod = 0}), utilS32DivMod(6, -3));
  EXPECT_EQ((util_div_s32{.quot = 2, .mod = 0}), utilS32DivMod(-6, -3));
}

TEST(Utilities, Bytes) {
  EXPECT_EQ(-0x3f5a7d23c9451a77,
            utilLoad8Bes64(array<unsigned char, 8>{0xc0, 0xa5, 0x82, 0xdc, 0x36,
                                                   0xba, 0xe5, 0x89}
                               .data()));
  EXPECT_EQ(0x7778, utilLoad8Beu16(array<unsigned char, 2>{0x77, 0x78}.data()));
  EXPECT_EQ(
      0xfec04bdc,
      utilLoad8Beu32(array<unsigned char, 4>{0xfe, 0xc0, 0x4b, 0xdc}.data()));
  EXPECT_EQ(0x2196c90b204059bd,
            utilLoad8Beu64(array<unsigned char, 8>{0x21, 0x96, 0xc9, 0x0b, 0x20,
                                                   0x40, 0x59, 0xbd}
                               .data()));
  array<unsigned char, 8> buffer{0x8a, 0x01, 0x7e, 0x26,
                                 0x00, 0x99, 0x08, 0x7f};
  utilStore8Beu16(0xf9fd, buffer.data());
  EXPECT_EQ(
      (array<unsigned char, 8>{0xf9, 0xfd, 0x7e, 0x26, 0x00, 0x99, 0x08, 0x7f}),
      buffer);
  utilStore8Beu64(0x94233cf6e524d22a, buffer.data());
  EXPECT_EQ(
      (array<unsigned char, 8>{0x94, 0x23, 0x3c, 0xf6, 0xe5, 0x24, 0xd2, 0x2a}),
      buffer);
}

TEST(Utilities, Multiply) {
  EXPECT_EQ((util_s_128{.low = 0xffff'ffff'ffff'ffff,
                        .high = -0x4000'0000'0000'0000}),
            utilS64WideningMul(-0x7fff'ffff'ffff'ffff, 0x7fff'ffff'ffff'ffff));
  EXPECT_EQ((util_s_128{.low = 1, .high = 0x3fff'ffff'ffff'ffff}),
            utilS64WideningMul(0x7fff'ffff'ffff'ffff, 0x7fff'ffff'ffff'ffff));
  EXPECT_EQ((util_s_128{.low = 0, .high = 0x4000'0000'0000'0000}),
            utilS64WideningMul(INT64_MIN, INT64_MIN));
  EXPECT_EQ(
      (util_s_128{.low = 0x8000'0000'0000'0000, .high = 0x3fff'ffff'ffff'ffff}),
      utilS64WideningMul(-0x7fff'ffff'ffff'ffff, INT64_MIN));
  EXPECT_EQ((util_s_128{.low = 0x8000'0000'0000'0000,
                        .high = -0x4000'0000'0000'0000}),
            utilS64WideningMul(INT64_MIN, 0x7fff'ffff'ffff'ffff));
}

TEST(Utilities, Clamp) {
  EXPECT_EQ(-76182297, utilS32Clamp(-76182297, -1134418608, 1411343426));
  EXPECT_EQ(67, utilS8Clamp(52, 67, 77));
}
