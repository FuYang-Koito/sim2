#include "random.h"

#include <assert.h>

#include "fnv_hash.h"
#include "processor.h"

static uint32_t fnv_1a_checksum;

void randomSetup(const uint32_t seed) {
  fnv_1a_checksum = fnv1A32(&seed, sizeof(seed));
}

uint32_t randomUint32(void) {
  const uint64_t cycle_counter = processorCycleCounter();
  fnv_1a_checksum =
      fnv1A32Update(&cycle_counter, sizeof(cycle_counter), fnv_1a_checksum);
  return fnv_1a_checksum;
}

uint32_t randomUint32Less(uint32_t limit) {
  assert(limit > 0U);

  // reference: Fast Random Integer Generation in an Interval
  // ACM Transactions on Modeling and Computer Simulation 29 (1), 2019
  // https://arxiv.org/abs/1805.10941
  uint64_t product = (uint64_t)limit * (uint64_t)randomUint32();
  uint32_t low = (uint32_t)product;
  if (low < limit) {
    // Same as <0x1'0000'0000 % limit>.  Written this way because MISRA
    // rule 10.1 does not allow applying the unary - to an unsigned number.
    uint32_t threshold = (uint32_t)(1U + ~limit) % limit;
    // We try getting a random int in the valid range a fixed number of times so
    // we do not get stuck in a (pseudo-probabilistic) infinite loop. In the
    // worst case: limit = (UINT32_MAX/2) + 1, max_valid = (UINT32_MAX/2) + 1.
    // The probability that we do not get a random number in the valid range
    // after x attempts is: ((UINT32_MAX/2 - 1)/(UINT32_MAX))**x
    // For  x = 32, the probability is about 2.5e-10
    for (int i = 0; i < 32 && low < threshold; i++) {
      product = (uint64_t)limit * (uint64_t)randomUint32();
      low = (uint32_t)product;
    }
  }
  return (uint32_t)(product >> 32);
}
