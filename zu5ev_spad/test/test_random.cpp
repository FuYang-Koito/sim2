#include <gtest/gtest.h>

#include <array>
#include <cassert>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <random>

#include "processor.h"
#include "random.h"

using namespace std;

// Source of randomness from hardware
// mersenne twister for predictable prng
static optional<mt19937> generator;

uint64_t processorCycleCounter(void) {
  assert(generator.has_value());
  uint32_t low = (*generator)();
  uint32_t high = (*generator)();
  return low | (uint64_t)high << 32;
}

namespace {
class RandomTest : public ::testing::Test {
 protected:
  void SetUp() override {
    auto seed = random_device{}();
    cerr << "using seed: " << seed << "\n";
    generator = mt19937(seed);
    randomSetup((*generator)());
  }
};
}  // namespace

TEST_F(RandomTest, Seed) {
  // We expect the same seed to give us different values, subject to clock
  assert(generator.has_value());
  uint32_t seed1 = (*generator)();
  uint32_t seed2 = (*generator)();

  randomSetup(seed1);
  uint32_t previous = randomUint32();
  // Resets the random number generator
  randomSetup(seed1);
  ASSERT_NE(previous, randomUint32());

  // We expect two different seeds to give different numbers, w/o clock
  randomSetup(seed2);
  ASSERT_NE(previous, randomUint32());
}

TEST_F(RandomTest, Subsequent) { ASSERT_NE(randomUint32(), randomUint32()); }

TEST_F(RandomTest, Distribution) {
  // Collect data on the distribution
  int64_t numSamples = 1000000;
  double sum = 0;
  double absDiffSum = 0;
  array<array<int64_t, 256>, 4> distribution{};
  uint32_t previous = 0;

  // Get the distribution for each byte
  for (int64_t i = 0; i < numSamples; ++i) {
    auto value = randomUint32();

    sum += value;
    absDiffSum += fabs((double)(int32_t)(value - previous));
    distribution[0][value & 0xFF]++;
    distribution[1][(value >> 8) & 0xFF]++;
    distribution[2][(value >> 16) & 0xFF]++;
    distribution[3][(value >> 24) & 0xFF]++;
    previous = value;
  }

  // Actual observations
  double ave = sum / (double)numSamples;
  double absDiffAve = absDiffSum / (double)numSamples;

  // Expected observations
  double expectedCount = (double)numSamples / 256.0;
  double expectedAve = 0.5 * UINT32_MAX;
  double expectedDiffAve = 0x1.0p30;

  // Tolerance on observations
  auto toleranceCount = expectedCount * 0.2;
  auto toleranceAve = expectedAve * 0.2;
  auto toleranceAbsDiffAve = expectedDiffAve * 0.2;

  // Verify observations
  ASSERT_GE(ave, expectedAve - toleranceAve);
  ASSERT_LE(ave, expectedAve + toleranceAve);
  ASSERT_GE(absDiffAve, expectedDiffAve - toleranceAbsDiffAve);
  ASSERT_LE(absDiffAve, expectedDiffAve + toleranceAbsDiffAve);

  for (const auto& byte_distribution : distribution) {
    for (const auto& count : byte_distribution) {
      ASSERT_GE(count, expectedCount - toleranceCount);
      ASSERT_LE(count, expectedCount + toleranceCount);
    }
  }
}

TEST_F(RandomTest, Between) {
  // Get the distribution for each byte
  int64_t numSamples = 100000;
  constexpr uint32_t limit = 200;
  array<int64_t, limit> distribution{};
  for (int64_t i = 0; i < numSamples; ++i) {
    uint32_t value = randomUint32Less(limit);
    ASSERT_LT(value, limit);
    distribution[value]++;
  }

  // Check the distribution
  double expectedCount = (double)numSamples / limit;
  // 20% toleranceCount
  auto toleranceCount = expectedCount * 0.2;

  for (const auto& count : distribution) {
    ASSERT_GE(count, expectedCount - toleranceCount);
    ASSERT_LE(count, expectedCount + toleranceCount);
  }
}
