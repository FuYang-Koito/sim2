// This file contains stuff for using the PWM generator hardware.
//
// The PWM generator hardware contains a counter.  Its period is a PWM cycle.
// The period is configured using registers.  The hardware has a number of
// output channels.  Each channel contains a single output bit.  Within each PWM
// cycle, an output can pulse once.  Each channel's pulse length and position
// are configured using registers.
//
// The hardware may generate an interrupt at the start of a PWM period.  The
// number of PWM periods between 2 interrupts is configured using registers.  It
// is an interrupt cycle.  Changing a channel's configuration such as the duty
// cycle changes the value read back from the register right away.  But the new
// configuration only takes effect in the new interrupt cycle.
//
// The hardware has a wall clock input and 2 capture inputs.  In order to help
// with synchronizing to the rest of the system, it captures the wall clock
// input and the time when the capture input toggles.  It can also be configured
// to synchronize to the signals automatically.

#ifndef PWM_GENERATOR_H
#define PWM_GENERATOR_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

struct pwm_generator_registers_status_bits_t {
  // The hardware sets this bit when the processor sets the `enable_request'
  // bit.  If the `reset_on_interrupt_overrun' bit is set, the hardware clears
  // it when an interrupt overrun occurs.
  uint32_t enable_actual : 1;
  // An interrupt is generated every certain number of PWM cycles as configured
  // by the `interrupt_divisor_1' register.  This bit in the control register is
  // set when that happens.  It stays set until the program acknowledges the
  // interrupt by writing to bit 0 of the `actions' register.
  uint32_t interrupt_pending : 1;
  // This bit gets set if the processor has not acknowledged the interrupt by
  // the end of the interrupt cycle.  This should not normally happen.  The bit
  // can only be cleared by disabling and enabling the entire module again.
  uint32_t interrupt_overrun : 1;
  // This bit gets set when an interrupt overrun causes the `enable_actual' bit
  // to clear.  It can only be cleared by disabling and enabling the entire
  // module again.
  uint32_t disabled_by_interrupt_overrun : 1;
  // This bit is 1 if the previous interrupt cycle ended as a result of a
  // synchronization event.
  uint32_t sync_occurred : 1;
  uint32_t reserved_0    : 1;
  // The capture inputs.  They change whenever the inputs change.  They are
  // intended for troubleshooting.
  uint32_t capture_live : 2;
  // Which events are captured in the previous interrupt cycle.  From lease
  // significant to most significant, the bits mean rising edge of capture input
  // 0, the falling edge of capture input 0, the rising edge of capture input 1,
  // and the falling edge of capture input 1.
  uint32_t capture_occurred : 4;
  uint32_t reserved_1       : 20;
};

struct pwm_generator_registers_wall_clock_t {
  // The capture inputs go to bits 0 through 1 of the `sub_ns_4' register.  Bits
  // 0 through 13 from the wall clock input go to bits 18 through 31 of the
  // `sub_ns_4' register.  Bits 14 through 45 from the input go to the `ns_4'
  // register.  Bits 46 through 77 from the input go to the `s_low' register.
  // Bits 78 through 93 from the input go to bits 0 through 15 of the `s_high'
  // register.  Other bits of the registers are 0.
  uint32_t sub_ns_4, ns_4, s_low, s_high;
};

struct pwm_generator_registers_config_bits_t {
  // Setting this bit starts the module.  The hardware sets the `enable_actual'
  // bit in the status register when this bit changes from 0 to 1.  The other
  // registers can be configured when this bit is 0.  When the module is
  // disabled, all outputs are 0 regardless of the polarity setting.
  uint32_t enable_request : 1;
  // This bit controls what happens when a new interrupt is generated before the
  // previous interrupt is acknowledged.  If this bit is clear, the hardware
  // outputs the same duty cycles as in the previous interrupt cycle.  If this
  // bit is set, the hardware clears the `enable_actual' bit and sets all
  // outputs to 0 regardless of the polarity setting.  The program needs to
  // reset the entire module by clearing and setting the `enable_request' bit
  // again.
  uint32_t reset_on_interrupt_overrun : 1;
  uint32_t reserved_0                 : 3;
  // The source for synchronization.
  //
  //   - 1 means the wall clock input.
  //   - 4 means the rising edge of capture input 0.
  //   - 5 means the falling edge of capture input 0.
  //   - 6 means the rising edge of capture input 1.
  //   - 7 means the falling edge of capture input 1.
  //   - Any other number means disabled.
  uint32_t sync_source : 3;
  // 1 less than the number of PWM cycles that generate an interrupt.
  uint32_t interrupt_divisor_1 : 8;
  // See the part for how to configure the wall clock synchronization event.
  uint32_t sync_wall_clock_shift : 4;
  uint32_t reserved_1            : 12;
};

struct pwm_generator_registers_channel_config_bits_t {
  // How the pulses are aligned.  0 means the start of the pulse is aligned to
  // the start of the PWM period.  1 means the center of the pulse is aligned to
  // the center of the PWM period.  The polarity bit can be used to align the
  // center of the space to the center of the PWM period.  The pulses can be
  // moved around on top of that according to the `channel_shift' registers.
  uint32_t center_pulse : 1;
  // Polarity.  0 means the pulse is high and idle is low.
  uint32_t polarity : 1;
  // When set, the channel only generates a pulse in the first PWM period in
  // every interrupt cycle.  The output in the following PWM periods will be the
  // `channel_polarity' bit.  It is good for generating markers.  The bit has no
  // effect when `interrupt_divisor_1' is 0 since the first PWM period always
  // generates a pulse.  When this bit is set and the `center_pulse' bit is
  // cleared, the `channel_pulse_duration' register can be set up to the number
  // of clock cycles in an interrupt period.  Then the output can control
  // something that needs a slower PWM input.
  uint32_t single_pulse_per_interrupt : 1;
  // When set, the pulse length of this channel is the `pulse_length' register
  // of the preceding channel plus that of this channel.  For example, this of
  // bit of channel 1 can be set in order for its pulse width to track that of
  // channel 0.  If this bit is set in channel 0, its pulse length is added to
  // that of the last channel.  The pulse lengths do not cascade.  If both
  // channel 1 and channel 2 have this bit set, the pulse length of channel 2
  // does not include that of channel 0.
  uint32_t add_pulse_length : 1;
  uint32_t reserved_0       : 28;
};

struct pwm_generator_registers_config_capture_config_t {
  // The input needs to stay the same for 1 more than this many clock cycles.
  uint32_t glitch_filter : 8;
  uint32_t reserved_0    : 24;
};

struct pwm_generator_registers_channel_config_t {
  struct pwm_generator_registers_channel_config_bits_t bits;
  // The inclusive limit of the pulse length.  When `add_pluse_length' is set,
  // the limit is applied after the pulse length from the preceding channel is
  // added.  The limit of the preceding channel is not used.  If the min limit
  // is configured to be larger than the max limit, the resulting pulse length
  // is the max limit.  The program can easily apply limits to numbers.  The
  // configuration is intended for making sure that linked channels work right,
  // and for reducing damage to the hardware in case the program has a problem.
  uint32_t pulse_length_min, pulse_length_max;
  // The length of the pulse in half clock cycles.  When
  // `single_pulse_per_interrupt', `polarity', `add_pulse_length', and `shift'
  // are 0, 0 means that the output is always low while <2 * (1 + period_1)>
  // means that the output is always high.  When 2 channels are set up to track,
  // it is be sensible to allow the channel with the shorter pulse length to
  // output no pulse when the other channel's pulse length is below the
  // configured difference.  Thus the hardware treats this number as signed.
  int32_t pulse_length;
  // For moving around the pulses.  In half clock cycles.  Positive means to
  // delay.  It is good for compensating for skew in the signal path for example
  // in the low and high side drivers.  If `single_pulse_per_interrupt' is 0,
  // the combination of this register and the pulse_length register makes the
  // pulse start before the period or end after the period, then those parts
  // will be truncated.  If `single_pulse_per_interrupt' is 1, only the parts
  // that overflow from the interrupt period are truncated.
  int32_t shift;
  uint32_t reserved_0[11];
};
static_assert(sizeof(struct pwm_generator_registers_channel_config_t) == 64u);

typedef struct pwm_generator_registers_t {
  // Address 0x0.  Reads 0xbd278505.
  const uint32_t magic;
  // Address 0x4.
  const struct pwm_generator_registers_status_bits_t status_bits;
  // Address 0x8. The number of channels the module has.
  const uint32_t channel_count;
  // Address 0xc.  The number of clock cycles from the interrupt being generated
  // to being acknowledged.  It updates when an interrupt is acknowledged.  It
  // does not change when an interrupt overruns.  It is greater than 0 and less
  // than the number of clock cycles in an interrupt period because equal to the
  // period would mean an interrupt overrun.
  const uint32_t interrupt_processing_duration;
  // Address 0x10.  The wall clock when the interrupt occurred.  If the cycle
  // ends as a result of synchronizing to the wall clock, the first value that
  // causes bit 31 of the processed wall clock time to be 0 is captured.  If the
  // cycle ends as a result of synchronizing to the capture input, and
  // `sync_phase_add' is configured to 0, the input right after the selected
  // edge is captured.
  const struct pwm_generator_registers_wall_clock_t captured_wall_clock;
  // Address 0x20.  The current wall clock input.  Reading `sub_ns_4' latches
  // the other 3 registers.  This is intended for debugging.
  const struct pwm_generator_registers_wall_clock_t live_wall_clock;
  // Address 0x30.  1 less than the number of clock cycles that have passed
  // since the beginning of the interrupt cycle.  It is greater than or equal to
  // 0 and less than the number of clock cycles in an interrupt period.  It
  // changes constantly.
  const uint32_t since_interrupt_1;
  // Address 0x34.  1 less than the actual duration of the previous interrupt
  // cycle in clock cycles.  This number can be off from the nominal due to
  // synchronization.
  const uint32_t actual_duration_1;
  // Address 0x38.  Time from the start of the interrupt period to the first and
  // last rising or falling edge in the interrupt period.  The numbers are
  // greater than or equal to 0 and less than the number of clocks in the
  // interrupt period.  These registers update at the interrupt following the
  // edge.  If the period ends as the result of a capture, `capture_last_edge'
  // is 1 less than the actual length of the period in clock cycles.  See the
  // doc for the `capture_occurred' register for what events the 4 numbers
  // correspond to.
  const uint32_t capture_last_edge[4], capture_first_edge[4];
  // Address 0x58.  The number of capture events in each channel that occurred
  // during the previous interrupt cycle.
  const uint32_t capture_count[4];
  uint32_t reserved[29];
  // Address 0xdc.
  //
  // Reads 0.
  //
  // Write 1 to acknowledge the interrupt.  The program should write to this bit
  // in every interrupt period after updating the thresholds.  If the
  // `reset_on_interrupt_overrrun' bit is 0, the double-buffered thresholds are
  // updated at the start of the next interrupt cycle even if the interrupt is
  // not acknowledged during this cycle.  If this register is not written to by
  // the time the next interrupt period starts, the `interrupt_overrun' bit will
  // be set.  If the interrupt is already acknowledged, writing to this bit
  // again has no effect.
  //
  // Write 2 to make the hardware load the configuration registers without
  // waiting for the next interrupt cycle.
  uint32_t actions;
  // Address 0xe0.
  struct pwm_generator_registers_config_bits_t config_bits;
  // Address 0xe4.
  struct pwm_generator_registers_config_capture_config_t capture_config[2];
  // Address 0xec.  1 less than the nominal number of clocks in a PWM period and
  // also twice the number of clock cycles from the start of the PWM period to
  // the center of the pulse when center_pulse is 1.  The actual number of
  // clocks in the period is inclusively between
  // <period_nominal_1 + 1 - period_tolerance_lower> and
  // <period_nominal_1 + 1 + period_tolerance_upper>.  Writing to this
  // register when the module is running changes next interrupt cycle's period.
  // This is useful for using the program to filter the synchronization inputs
  // or synchronizing to something other than the synchronization inputs
  // connected to the hardware.  In order to adjust the interrupt period by a
  // number that is not a multiple of the number of PWM periods in the interrupt
  // period, it is necessary to configure the tolerance.
  uint32_t period_nominal_1;
  // Address 0xf0.  How the synchronization event is generated.
  //
  // When `sync_source' is 1, the synchronization event comes from the wall
  // clock input.  The Ethernet MAC outputs 94 bits of time.  Bits 0 through 15
  // are sub-nanoseconds.  Bits 16 through 45 are nanoseconds.  Bits 46 through
  // 94 are seconds.  The nanosecond and sub-nanosecond parts of the wall clock
  // input are scaled and offset.  A synchronization event is generated when the
  // scaled and offset wall clock time overflows.  Like this.
  //
  //    negedge {{wall_clock[45 : 0] *
  //              sync_wall_clock_multiply}[40 - sync_wall_clock_shift +: 32] +
  //             sync_phase_add}[31]
  //
  // The resulting period is this.
  //
  //    2**56 ns / (sync_wall_clock_multiply * 2**sync_wall_clock_shift)
  //
  // The numbers can be configured like this.
  //
  //    sync_wall_clock_shift = floor(log2(33.554 432 ms / period))
  //    sync_wall_clock_multiply =
  //        2**32 * 16.777 216 ms / period / 2**sync_wall_clock_shift
  //
  // For example, to generate a synchronization event 32 768 times a second,
  // `sync_wall_clock_multiply' should be 0x89705f41, and
  // `sync_wall_clock_shift' should be 10.
  //
  // When sync_source is 4 through 7, the synchronization event comes from the
  // capture inputs.  The delay in clock cycles from the
  // edge of the input signal to the sync event is
  // <sync_phase_add + glitch_filter>. If a second edge of the configured
  // polarity passes the glitch filter but occurs within <sync_phase_add> clock
  // cycles, the second one is ignored.
  //
  // The hardware loads the configuration at the start of the interrupt period.
  // If a synchronization event is generated at the start of the interrupt
  // period, it will be ignored by the hardware unless the tolerance is
  // configured to be almost as large as the nominal period.  Thus it is usually
  // fine to change the configuration for synchronization when the module is
  // turned on.
  uint32_t sync_phase_add, sync_wall_clock_multiply;
  // Address 0xf8.  A new PWM period starts if a synchronization event happens
  // within the window defined by These registers register.  If no said event
  // happens within the window, a new PWM period starts after
  // <period_nominal_1 + 1 + period_tolerance_upper> clock cycles.  In the case
  // that `interrupt_divisor_1' is not 0, the configured tolerance only applies
  // to the last PWM cycle leading up to an interrupt.  The other cycles are
  // exactly the nominal period.  Writing to this register when the module is
  // running changes the next interrupt cycle's period tolerance.
  uint32_t period_tolerance_lower, period_tolerance_upper;
  struct pwm_generator_registers_channel_config_t channel_config[];
} pwm_generator_registers_t;
static_assert(sizeof(struct pwm_generator_registers_t) == 256u);

#ifdef __cplusplus
}
#endif
#endif  // PWM_GENERATOR_H
