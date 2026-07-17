#include <gtest/gtest.h>

#include <array>
#include <span>
#include <string_view>

#include "fnv_hash.h"

using namespace std;

static void test_case(span<const unsigned char> input, uint32_t target) {
  EXPECT_EQ(fnv1A32(input.data(), input.size()), target);
}

static void test_case(string_view input, uint32_t target) {
  EXPECT_EQ(fnv1A32(input.data(), input.size()), target);
}

TEST(Fnv, Fnv1A32) {
  // This was the first web search result that contained test vectors.
  // https://github.com/sindresorhus/fnv1a?tab=readme-ov-file#usage
  test_case("🦄🌈"sv, 2868248295);
}

// Empty input test
TEST(FnvHashTest, Fnv1A32_EmptyInput) { test_case(""sv, 0x811c9dc5); }

// Binary data test
TEST(FnvHashTest, Fnv1A32_BinaryData) {
  test_case(array<unsigned char, 7>{0x00, 0x01, 0x02, 0x03, 0xFF, 0xFE, 0xFD},
            1499364339);
}

// Standard test vectors
TEST(Fnv, Fnv1A32_StandardVectors) {
  test_case("a"sv, 0xe40c292c);
  test_case("foobar"sv, 0xbf9cf968);
  test_case("hello"sv, 0x4f9f2cab);
}

// Large input test
TEST(Fnv, Fnv1A32_LargeInput) {
  vector<uint8_t> large_data(1000, 'A');
  test_case(large_data, 481829581);
}
