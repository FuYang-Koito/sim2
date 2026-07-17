#ifndef ABZ_READER_H
#define ABZ_READER_H

#include <inttypes.h>

typedef struct {
  // Read-write registers.
  uint32_t control;
#define ABZ_READER_CONTROL_ENABLE 1u
  // When set, the AXIS output is valid even if the Z pulse was not encountered.
#define ABZ_READER_CONTROL_VALID_WITHOUT_Z 2u
  // Pulses less than or equal to this many clock cycles are ignored.  The max
  // is 63.
  uint32_t glitch_filter_threshold;
  // The number of ticks in a revolution minus 4.
  uint32_t ticks_per_rev_4;
  // The number to add to the AXIS output.  It does not affect the number read
  // by the CPU from the `total_count` and `count_within_rev` registers.  It
  // affects the number read from the `modulo_count` register.
  int32_t axis_output_offset;
  // The modulus to use for the modulus position output.
  uint32_t modulo_position_modulus;
  // Read-only registers.
  const uint32_t status;
#define ABZ_READER_STATUS_GOT_Z 4u
  const uint32_t total_count;
  const uint32_t modulo_count;
  // The number of ticks occurred since the last capture signal.
  const int32_t ticks_since_capture;
  // Position within a revolution.
  const int32_t count_within_rev;
  // The number of clock cycles between the last 2 ticks.  The sign indicates
  // the direction.  Saturates at -0x7fffffff and 0x7fffffff.  0 means the speed
  // should be 0.
  const int32_t clocks_between_ticks;
  // The number of clock cycles since the last tick.  The sign indicates the
  // direction.  Saturates at -0x7fffffff and 0x7fffffff.
  const int32_t clocks_without_ticks;
} abz_reader_registers_t;

static void abz_reader_disable(volatile abz_reader_registers_t *registers)
{
  registers->control = 0;
}

static void abz_reader_setup(volatile abz_reader_registers_t *registers,
                             uint32_t extra_flags,
                             uint32_t glitch_filter_threshold,
                             uint32_t ticks_per_rev, uint32_t modulus)
{
  // Disable it while the parameters are being updated.
  abz_reader_disable(registers);

  registers->glitch_filter_threshold =
      glitch_filter_threshold > 63u ? 63u : glitch_filter_threshold;
  // The parameter is passed without subtracting 4 to make it easy to use.  0
  // means a Z pulse always resets the position to 0.
  registers->ticks_per_rev_4         = ticks_per_rev - 4;
  registers->modulo_position_modulus = modulus;
  registers->control                 = ABZ_READER_CONTROL_ENABLE | extra_flags;
}

#endif  // ABZ_READER_H
