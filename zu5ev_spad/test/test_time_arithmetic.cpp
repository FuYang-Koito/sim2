#include <gtest/gtest.h>

#include "firmware_time.h"

using namespace std;

TEST(TimeArithmetic, Add) {
  EXPECT_EQ((time_point_t{.s = 0x4018'5645'2d47, .ns = 380'611'304}),
            timeAddMod({.s = 0x1f61'7087'dced, .ns = 733'948'035},
                       {.s = 0x20b6'e5bd'5059, .ns = 646'663'269}));
  EXPECT_EQ((time_point_t{.s = 0x1f61'7087'dced, .ns = 733'948'035}),
            timeAddMod({.s = 0x1f61'7087'dced, .ns = 733'948'035}, {}));
  EXPECT_EQ((time_point_t{.s = 0xfeaa'8aca'8c95, .ns = 380'611'304}),
            timeAddMod({.s = 0x1f61'7087'dced, .ns = 733'948'035},
                       {.s = -0x20b6'e5bd'5059, .ns = 646'663'269}));
}

TEST(TimeArithmetic, Subtract) {
  int32_t difference_ns;
  EXPECT_EQ(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 684'599'761},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761}, 0,
                                  0, &difference_ns),
      0);
  EXPECT_EQ(difference_ns, 0);
  EXPECT_LT(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 684'599'760},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761}, 0,
                                  0, &difference_ns),
      0);
  EXPECT_EQ(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 684'599'760},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761},
                                  -1, 0, &difference_ns),
      0);
  EXPECT_EQ(difference_ns, -1);
  EXPECT_GT(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 684'599'762},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761}, 0,
                                  0, &difference_ns),
      0);
  EXPECT_EQ(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 684'599'762},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761}, 0,
                                  1, &difference_ns),
      0);
  EXPECT_EQ(difference_ns, 1);
  EXPECT_EQ(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 387'898'637},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761},
                                  -296'701'124, 0, &difference_ns),
      0);
  EXPECT_EQ(difference_ns, -296'701'124);
  EXPECT_LT(
      timeSubtractModCheckedNsS32({.s = 0x73fe'67c0'bd9a, .ns = 387'898'637},
                                  {.s = 0x73fe'67c0'bd9a, .ns = 684'599'761},
                                  -296'701'123, 0, &difference_ns),
      0);
}
