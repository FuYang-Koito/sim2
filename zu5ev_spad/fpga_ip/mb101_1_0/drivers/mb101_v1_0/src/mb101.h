#ifndef MB101_H
#define MB101_H

#include <inttypes.h>

enum {
  // When this bit is cleared, the 32-bit reading is the sign extension of the
  // encoder reading.  When it is set, the 32-bit reading is the encoder reading
  // with the turn count.
  MB101_WRAPPER_FLAGS_TURN_COUNT_ENABLED = 1,
};

typedef struct {
  // Registers in the original IP.  Refer to the documentation for MB101.
  uint32_t original[64];

  // Registers we added.
  const int32_t first_slave_position;
  // This number is added to the encoder reading.
  int32_t first_slave_position_offset;
  uint32_t flags;
} mb101_wrapper_registers_t;

#endif
