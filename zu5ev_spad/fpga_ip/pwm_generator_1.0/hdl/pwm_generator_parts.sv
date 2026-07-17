package pwm_generator_register_layout;
  typedef struct {
    logic [13 : 0] sub_ns_4;
    logic [17 : 2] reserved_0;
    logic [1 : 0] bits;
    logic [31 : 0] ns_4, s_low;
    logic [31 : 16] reserved_1;
    logic [15 : 0] s_high;
  } wall_clock_t;
  typedef struct {
    logic [31 : 0] magic;
    logic [31 : 12] bits_reserved_1;
    logic [3 : 0] capture_occurred;
    logic [1 : 0] capture_live;
    logic bits_reserved_0, sync_occurred, disabled_by_interrupt_overrun,
          interrupt_overrun, interrupt_pending, enable_actual;
    logic [31 : 0] channel_count, interrupt_processing_duration;
    wall_clock_t captured_wall_clock, live_wall_clock;
    logic [31 : 0] since_interrupt_1, actual_duration_1, capture_last_edge[4],
                   capture_first_edge[4], capture_count[4];
  } status_t;
  localparam int unsigned STATUS_START = 0, STATUS_LATCH_WALL_CLOCK = 8,
                          STATUS_END = 25;
  typedef struct {
    logic [31 : 20] bits_reserved_1;
    logic [3 : 0] sync_wall_clock_shift;
    logic [7 : 0] interrupt_divisor_1;
    logic [2 : 0] sync_source;
    logic [4 : 2] bits_reserved_0;
    logic reset_on_interrupt_overrun, enable_request;
    logic [31 : 0] capture_glitch_filter[2], period_nominal_1, sync_phase_add,
                   sync_wall_clock_multiply, period_tolerance_lower,
                   period_tolerance_upper;
  } config_common_t;
  localparam int unsigned CONFIG_COMMON_ACTIONS = 55, CONFIG_COMMON_START = 56,
                          CONFIG_COMMON_END = 63;
  typedef struct {
    logic [31 : 4] bits_reserved_0;
    logic add_pulse_length, single_pulse_per_interrupt, polarity, center_pulse;
    logic [31 : 0] pulse_length_min, pulse_length_max;
    logic signed [31 : 0] pulse_length, shift;
  } config_channel_t;
  localparam int unsigned CONFIG_CHANNEL_START = 64, CONFIG_CHANNEL_SIZE = 16,
                          CONFIG_CHANNEL_USED = 5;
endpackage : pwm_generator_register_layout

module pwm_generator_control
    import pwm_generator_register_layout::*;
    #(parameter int unsigned CHANNEL_COUNT = 1)
    (// If the new cycle starts as a result of synchronization, these 2 signals
     // are high on the clock cycle following that when sync_in is high.
     output logic new_interrupt_cycle, new_short_cycle,
     output logic sync_out, enable, interrupt_periodic, interrupt_error,
     output config_common_t config_common,
     output config_channel_t config_channel[CHANNEL_COUNT],
     output status_t status,
     // This module filters this signal based on the configuration registers.
     input logic sync_in,
     input logic acknowledge_interrupt, update_config,
     // The configuration input can change at any time.  This module saves it.
     input logic [31 : 0]
         config_in[CONFIG_CHANNEL_START + CONFIG_CHANNEL_SIZE * CHANNEL_COUNT],
     input logic clock, resetn);
  // High for 1 clock cycle at the end of a cycle.  The new_interrupt_cycle and
  // new_short_cycle signals are high in the next clock cycle.
  logic end_interrupt_cycle, end_short_cycle;

  // Save the config.  It should be saved when the module is first enabled and
  // in every interrupt cycle.  The `enable' bit is low for 1 clock cycle after
  // the processor enables the hardware by writing to the `config_bits'
  // register.  The `config_common_live.enable_request' bit is high once the
  // register is the new value.  So the former is used to tell when to update
  // the saved configuration.
  // There is a problem with Vivado 2024.1.  Copying directly from the array to
  // the structs results in random data when simulating.
  logic [(CONFIG_COMMON_END + 1 - CONFIG_COMMON_START) * 32 - 1 : 0]
      config_common_unpacked;
  logic [CONFIG_CHANNEL_SIZE * 32 - 1 : 0]
      config_channel_unpacked[CHANNEL_COUNT];
  always_comb begin
    config_common_unpacked = {
        >>{config_in[CONFIG_COMMON_START : CONFIG_COMMON_END]}};
    foreach (config_channel_unpacked[i])
      config_channel_unpacked[i] = {
          >>{config_in[CONFIG_CHANNEL_START + CONFIG_CHANNEL_SIZE * i +:
                       CONFIG_CHANNEL_USED]}};
  end
  wire config_common_t config_common_live;
  assign {>>{config_common_live}} = config_common_unpacked;
  always_ff @(posedge clock)
    if (!resetn) begin
      config_common <= '{default: '0};
      config_channel <= '{default: '0};
    end else if (!enable || end_interrupt_cycle || update_config) begin
      config_common <= config_common_live;
      foreach (config_channel[i])
        {>>{config_channel[i]}} <= config_channel_unpacked[i];
    end

  // Figure out when to enable the module.
  enum {
    STATE_DISABLED_BY_REQUEST,
    STATE_INTERRUPT_PENDING,
    STATE_INTERRUPT_HANDLED,
    STATE_DISABLED_BY_INTERRUPT_OVERRUN
  } state;
  assign interrupt_periodic = state == STATE_INTERRUPT_PENDING,
         interrupt_error = state == STATE_DISABLED_BY_INTERRUPT_OVERRUN;
  // The status bit in the register.  It gets set even if the
  // `reset_on_interrupt_overrun' bit is disabled.
  logic interrupt_overrun;
  always_ff @(posedge clock)
    if (!resetn || !config_common_live.enable_request) begin
      state = STATE_DISABLED_BY_REQUEST;
      enable = 1'b0;
      interrupt_overrun = 1'b0;
    end else begin
      unique case (state)
        STATE_DISABLED_BY_REQUEST:
          state = STATE_INTERRUPT_PENDING;
        STATE_INTERRUPT_PENDING:
          if (end_interrupt_cycle && !acknowledge_interrupt) begin
            interrupt_overrun = 1'b1;
            if (config_common.reset_on_interrupt_overrun)
              state = STATE_DISABLED_BY_INTERRUPT_OVERRUN;
          end else if (!end_interrupt_cycle && acknowledge_interrupt)
            state = STATE_INTERRUPT_HANDLED;
        STATE_INTERRUPT_HANDLED:
          if (end_interrupt_cycle)
            state = STATE_INTERRUPT_PENDING;
        STATE_DISABLED_BY_INTERRUPT_OVERRUN:
          ;
      endcase
      enable =
          state == STATE_INTERRUPT_PENDING || state == STATE_INTERRUPT_HANDLED;
    end

  // Count clock cycles.
  // The number of clock cycles since the start of the PWM period.
  logic [32 : 0] clocks_short;
  // The number of PWM periods that have passed in the interrupt period.
  logic [7 : 0] periods;
  always_ff @(posedge clock)
    if (!enable || end_interrupt_cycle) begin
      clocks_short <= '0;
      periods <= '0;
    end else if (end_short_cycle) begin
      clocks_short <= '0;
      periods <= periods + 'd1;
    end else
      clocks_short <= clocks_short + 'd1;

  // Figure out when the cycle ends.
  logic sync_used, sync_used_next;
  always_comb begin
    end_short_cycle = 1'b0;
    end_interrupt_cycle = 1'b0;
    sync_used_next = sync_used;
    if (periods >= config_common.interrupt_divisor_1) begin
      if (sync_in &&
          34'(clocks_short) + 34'(config_common.period_tolerance_lower) >=
              config_common.period_nominal_1) begin
        end_short_cycle = 1'b1;
        end_interrupt_cycle = 1'b1;
        sync_used_next = 1'b1;
      end else if (clocks_short >= 33'(config_common.period_tolerance_upper) +
                                       33'(config_common.period_nominal_1))
      begin
        end_short_cycle = 1'b1;
        end_interrupt_cycle = 1'b1;
        sync_used_next = 1'b0;
      end
    end else if (clocks_short >= config_common.period_nominal_1)
      end_short_cycle = 1'b1;
  end
  always_ff @(posedge clock)
    if (!enable) begin
      // The new cycle signals are used by things to load the config.  The
      // config should be loaded the first time they start.  So these signals
      // are reset to 1.
      new_short_cycle <= 1'b1;
      new_interrupt_cycle <= 1'b1;
      sync_out <= 1'b0;
    end else begin
      new_short_cycle <= end_short_cycle;
      new_interrupt_cycle <= end_interrupt_cycle;
      sync_out <= new_interrupt_cycle;
    end
  // This bit indicates how the cycle ends.  It should be accessible even if
  // the cycle ending causes an interrupt overrun disabling most of the other
  // stuff.  So the enable request bit instead of the enable bit is used to
  // reset it.
  always @(posedge clock)
    if (!config_common_live.enable_request)
      sync_used <= 1'b0;
    else
      sync_used <= sync_used_next;

  // Figure out what the registers should read.
  assign status = '{
    status_final.enable_actual : enable,
    status_final.interrupt_pending : interrupt_periodic,
    status_final.interrupt_overrun : interrupt_overrun,
    status_final.disabled_by_interrupt_overrun :
        state == STATE_DISABLED_BY_INTERRUPT_OVERRUN,
    sync_occurred: sync_used,
    default: '0
  };
endmodule : pwm_generator_control

// This module delays the input pulse by 1 more than the configured number of
// clock cycles.  If another pulse appears at the input within that number of
// clock cycles since the previous input pulse, the second one is ignored.
module pwm_generator_generate_sync_delay
    (output logic pulse_delayed,
     input logic pulse_in,
     input logic [31 : 0] delay,
     input logic clock, resetn);
  logic [31 : 0] since_start;
  logic started;
  always_ff @(posedge clock)
    if (!resetn) begin
      since_start <= '0;
      started <= 1'b0;
    end else begin
      since_start <= started && since_start < delay ? since_start + 'h1 : '0;
      started <= pulse_in || started && since_start < delay;
    end
  assign pulse_delayed = started && since_start >= delay;
endmodule : pwm_generator_generate_sync_delay

// This module applies a glitch filter to the capture inputs.  The delay is 2
// clock cycles more than the configuration.
module pwm_generator_capture_filter
    #(parameter bit USE_IO_FF = 1'b1)
    (output logic filtered, rising, falling,
     input logic unfiltered,
     input logic [7 : 0] window,
     input logic clock, resetn);
  // Register.
  wire logic unfiltered_1;
  generate
    if (USE_IO_FF) begin : connect_io_ff
      IDDR #(.DDR_CLK_EDGE("SAME_EDGE_PIPELINED"))
          add_register(.Q1(unfiltered_1),
                       .Q2(),
                       .C(clock),
                       .CE(1'b1),
                       .D(unfiltered),
                       .R(1'b0),
                       .S(1'b0));
    end : connect_io_ff else begin : connect_ff
      xpm_cdc_single #(.DEST_SYNC_FF(2),
                       .SRC_INPUT_REG(0))
          add_register(.dest_clk(clock),
                       .dest_out(unfiltered_1),
                       .src_clk(1'b0),
                       .src_in(unfiltered));
    end : connect_ff
  endgenerate
  // Remove glitches.
  logic unfiltered_prev, filtered_prev, filtered_valid;
  logic [7 : 0] since_change;
  wire logic [7 : 0] since_change_next = unfiltered_prev != unfiltered_1 ? '0
                                         : since_change == '1
                                             ? '1
                                             : since_change + 'd1;
  always_ff @(posedge clock)
    if (!resetn) begin
      since_change <= '0;
      unfiltered_prev <= 1'b0;
      filtered_prev <= 1'b0;
      filtered_valid <= 1'b0;
    end else begin
      since_change <= since_change_next;
      unfiltered_prev <= unfiltered_1;
      filtered_prev <= filtered;
      if (since_change >= window) filtered_valid <= 1'b1;
    end
  assign filtered = since_change_next >= window ? unfiltered_1 : filtered_prev,
         rising = filtered_valid && filtered && !filtered_prev,
         falling = filtered_valid && !filtered && filtered_prev;
endmodule : pwm_generator_capture_filter

// This module selects a single sync signal from all sources based on the
// configuration.
module pwm_generator_generate_sync
    import pwm_generator_register_layout::*;
    #(parameter int unsigned CAPTURE_CHANNEL_COUNT = 2,
      parameter bit USE_IO_FF = 1'b1)
    (// If an input changing generates a sync pulse, the 3 output signals change
     // on the same clock cycle.
     output logic sync_selected,
     // High for 1 clock cycle when there is a capture event
     output logic [3 : 0] bits_events_out,
     output wall_clock_t wall_clock_out,

     input logic [93 : 0] wall_clock_in,
     input logic [CAPTURE_CHANNEL_COUNT - 1 : 0] bits_in,
     // The configuration should only change at the start of the cycle.  A sync
     // signal may be generated due to the configuration changing.  But a sync
     // signal at the start of a cycle is likely ignored downstream.
     input config_common_t config_common,
     input logic clock, resetn);
  // Generate a sync signal from the wall clock input.
  logic [77 : 0] wall_clock_scaled;
  logic wall_clock_bit, wall_clock_bit_old;
  wall_clock_t wall_clock_delayed[3];
  wire logic [1 : 0] bits_filtered;
  // As of version 2024.1, Vivado cannot simulate an indexed expression.  The
  // add and the indexing have to be separate.
  wire logic [31 : 0]
      wall_clock_bits_all =
          wall_clock_scaled[40 - config_common.sync_wall_clock_shift +: 32] +
          config_common.sync_phase_add;
  always_ff @(posedge clock) begin
    wall_clock_scaled <=
        {wall_clock_delayed[0].ns_4, wall_clock_delayed[0].sub_ns_4} *
        config_common.sync_wall_clock_multiply;
    wall_clock_bit <= wall_clock_bits_all[31];
    wall_clock_bit_old <= wall_clock_bit;
    wall_clock_delayed[0] <= '{
      sub_ns_4: wall_clock_in[13 : 0],
      bits: 'x,
      ns_4: wall_clock_in[45 : 14],
      s_low: wall_clock_in[77 : 46],
      s_high: wall_clock_in[93 : 78],
      default: '0
    };
    wall_clock_delayed[1 : 2] <= wall_clock_delayed[0 : 1];
    wall_clock_delayed[2].bits <= bits_filtered;
    wall_clock_out <= wall_clock_delayed[2];
  end

  // Generate sync signals from the separate bits input.
  wire logic [3 : 0] bits_events;
  generate
    for (genvar i = 0; i < 2; i++)
      if (i < CAPTURE_CHANNEL_COUNT) begin : connect_input
        pwm_generator_capture_filter #(.USE_IO_FF(USE_IO_FF))
            filter(.filtered(bits_filtered[i]),
                   .rising(bits_events[2 * i]),
                   .falling(bits_events[2 * i + 1]),
                   .unfiltered(bits_in[i]),
                   .window(config_common.capture_glitch_filter[i][7 : 0]),
                   .clock,
                   .resetn);
      end : connect_input else begin : connect_0
        assign bits_filtered[i] = 1'b0,
               bits_events[2 * i +: 2] = 2'b00;
      end : connect_0
  endgenerate
  logic [2 : 0] sync_source_prev;
  logic [3 : 0] bits_events_delayed;
  always_ff @(posedge clock)
    if (!resetn) begin
      sync_source_prev <= '0;
      bits_events_out <= '0;
      bits_events_delayed <= '0;
    end else begin
      sync_source_prev <= config_common.sync_source;
      bits_events_out <= bits_events_delayed;
      bits_events_delayed <= bits_events;
    end
  wire logic sync_from_bits;
  pwm_generator_generate_sync_delay
      delay_sync_from_bits(.pulse_delayed(sync_from_bits),
                           .pulse_in(bits_events[sync_source_prev[1 : 0]]),
                           .delay(config_common.sync_phase_add),
                           .clock,
                           .resetn(resetn && sync_source_prev ==
                                                 config_common.sync_source));

  // Select the source.
  always_ff @(posedge clock)
    if (!resetn)
      sync_selected <= 1'b0;
    else
      unique casex (config_common.sync_source)
        3'h1:
          sync_selected <= wall_clock_bit_old && !wall_clock_bit;
        3'b1xx:
          sync_selected <=
              sync_from_bits && sync_source_prev == config_common.sync_source;
        default:
          sync_selected <= 1'b0;
      endcase
endmodule : pwm_generator_generate_sync

module pwm_generator_capture
    import pwm_generator_register_layout::*;
    (output status_t status,
     input config_common_t config_common,
     input wall_clock_t wall_clock,
     input logic [3 : 0] capture,
     // If a new cycle starts as the result of a synchronization event, there
     // should be 1 clock cycle of delay from the wall clock and capture inputs
     // to the new cycle input.
     input logic new_cycle,
     // The live wall clock involves 4 registers.  This signal saves the second
     // to third registers.
     input logic latch_wall_clock,
     input logic acknowledge_interrupt,
     input logic enable, clock, resetn);
  // Count clock cycles in order to tell when the capture happened.
  logic [31 : 0] clocks;
  wire logic [32 : 0] clocks_inc = clocks + 'd1;
  always_ff @(posedge clock)
    if (!enable || new_cycle)
      clocks <= '0;
    else if (!clocks_inc[32])
      clocks <= clocks_inc[31 : 0];

  // Delay the inputs so what is saved matches what is used to synchronize.
  wall_clock_t wall_clock_delayed;
  always_ff @(posedge clock)
    wall_clock_delayed <= wall_clock;
  logic [3 : 0] capture_delayed;
  logic acknowledge_interrupt_delayed;
  always_ff @(posedge clock)
    if (!enable) begin
      capture_delayed <= '0;
      acknowledge_interrupt_delayed <= 1'b0;
    end else begin
      capture_delayed <= capture;
      acknowledge_interrupt_delayed <= acknowledge_interrupt;
    end

  // Capture.
  status_t accumulated, accumulated_next;
  always_ff @(posedge clock)
    if (!enable || new_cycle)
      accumulated <= '{default: '0};
    else
      accumulated <= accumulated_next;
  always_comb begin
    accumulated_next = accumulated;
    foreach (capture_delayed[i])
      if (capture_delayed[i]) begin
        automatic logic [32 : 0] capture_count_inc =
                                     accumulated_next.capture_count[i] + 'd1;
        if (!accumulated_next.capture_occurred[i])
          accumulated_next.capture_first_edge[i] = clocks;
        if (!capture_count_inc[32])
          accumulated_next.capture_count[i] = capture_count_inc[31 : 0];
        accumulated_next.capture_last_edge[i] = clocks;
        accumulated_next.capture_occurred[i] = 1'b1;
      end
  end

  // Save the captures at the end of the cycle.
  status_t saved;
  // The capture status should not disappear when the module is turned off by an
  // interrupt overrun.  So the actual enable signal is not used to reset this
  // register.  The registers should not indicate that anything has been
  // captured during the first interrupt period.  So the enable command in the
  // configuration register is used to reset this register.
  always_ff @(posedge clock)
    if (!config_common.enable_request)
      saved <= '{default: '0};
    else if (new_cycle) begin
      saved <= accumulated_next;
      saved.captured_wall_clock <= wall_clock_delayed;
      saved.actual_duration_1 <= clocks;
    end

  // Figure out how long the interrupt takes to process.
  logic [31 : 0] interrupt_processing_duration;
  always_ff @(posedge clock)
    if (!enable)
      interrupt_processing_duration <= '0;
    else if (acknowledge_interrupt_delayed)
      interrupt_processing_duration <= clocks;

  // Read back the live fields.
  wall_clock_t wall_clock_latched;
  // The live wall clock reading should still work when the module is turned off
  // by the enable bit.  This register is only reset when the entire module is
  // reset.
  always_ff @(posedge clock)
    if (!resetn)
      wall_clock_latched <= '{default: '0};
    else if (latch_wall_clock)
      wall_clock_latched <= wall_clock_delayed;
  always_comb begin
    status = saved;
    status.capture_live = wall_clock_delayed.bits;
    status.interrupt_processing_duration = interrupt_processing_duration;
    status.live_wall_clock = wall_clock_latched;
    status.live_wall_clock.bits = wall_clock_delayed.bits;
    status.live_wall_clock.sub_ns_4 = wall_clock_delayed.sub_ns_4;
    status.since_interrupt_1 = clocks;
  end
endmodule : pwm_generator_capture

// This module counts up by 2 on every clock cycle.  It restarts on the clock
// cycle after the reload input is high.  The counter saturates when reaching
// the max.
module pwm_generator_counter
    (output logic signed [32 : 0] count,
     input logic signed [32 : 0] start,
     input logic reload, resetn, clock);
  wire logic signed [32 : 0] count_inc = count + 'sd2;
  always_ff @(posedge clock)
    if (!resetn)
      count <= '0;
    else if (reload)
      count <= start;
    else if (count_inc >= 'sd0 || count < 'sd0)
      count <= count_inc;
    else
      count <= 33'shffffffff;
endmodule : pwm_generator_counter

// This module generates a single clock phase of the pulse output.
module pwm_generator_generate_pulse_phase
    import pwm_generator_register_layout::*;
    #(parameter bit signed [32 : 0] PHASE = 0)
    (output logic generated,
     input config_common_t config_common,
     input config_channel_t config_this,
     input logic [31 : 0] pulse_length,
     input logic counter_reload,
     input logic clock, resetn);
  // Count.  The case when the shift is 0 is simplest.  The counter for
  // generating the uncentered pulse starts from 0.  The counter for generating
  // the centered pulse starts from negative of the nominal period.  Both
  // counters increase by 1 every half clock period.  If the shift is not 0, the
  // shift is subtracted from the starting values.
  wire logic signed [32 : 0] count_uncentered, count_centered;
  pwm_generator_counter
      find_count_uncentered(.count(count_uncentered),
                            .start(PHASE - 33'(config_this.shift)),
                            .reload(counter_reload),
                            .resetn,
                            .clock),
      find_count_centered(.count(count_centered),
                          .start(PHASE -
                                 (33'(config_this.shift) +
                                  signed'(config_common.period_nominal_1))),
                          .reload(counter_reload),
                          .resetn,
                          .clock);

  // There is a clock cycle of delay from when the configuration
  // changes to when the pulse length is updated and the counters become 0.  To
  // prevent generating a pulse for a single clock cycle when the configuration
  // is new but the counters are still from the old cycle, the configuration
  // needs to be delayed.
  config_channel_t config_this_delayed;
  always_ff @(posedge clock)
    if (!resetn)
      config_this_delayed <= '{default: '0};
    else
      config_this_delayed <= config_this;

  // Generate.
  assign generated = config_this_delayed.polarity !=
                     (config_this_delayed.center_pulse
                          ? signed'({count_centered, 1'b1} +
                                    {2'h0, pulse_length}) >= 'sd0 &&
                                count_centered < signed'({pulse_length[31 : 1]})
                          : count_uncentered >= 'sd0 &&
                                count_uncentered < signed'(pulse_length));
endmodule : pwm_generator_generate_pulse_phase

module pwm_generator_generate_pulse
    import pwm_generator_register_layout::*;
    #(parameter bit USE_IO_FF = 1'b1)
    (output logic generated,
     // The configuration registers for this channel and for the preceding
     // channel.  These should only change when new_interrupt_cycle changes from
     // 0 to 1.
     input config_channel_t config_this, config_linked,
     input config_common_t config_common,
     // These signals should be 1 in the clock cycle before the counters are 0.
     // new_interrupt_cycle must be 1 on the first clock cycle where resetn is
     // 1.
     input logic new_short_cycle, new_interrupt_cycle,
     input logic clock, resetn);
  // Compute the clamped pulse length.
  logic [31 : 0] pulse_length;
  always_ff @(posedge clock)
    if (new_interrupt_cycle) begin : find_pulse_length
      automatic logic signed [32 : 0]
          pulse_length_unclamped = config_this.add_pulse_length
                                       ? 33'(config_this.pulse_length) +
                                             33'(config_linked.pulse_length)
                                       : config_this.pulse_length;
      // The processor can configure the max less than the min.  In that case
      // the max is used.
      pulse_length <=
          config_this.pulse_length_max <= config_this.pulse_length_min ||
                  pulse_length_unclamped >
                      signed'({1'b0, config_this.pulse_length_max})
              ? config_this.pulse_length_max
          : pulse_length_unclamped <
                  signed'({1'b0, config_this.pulse_length_min})
              ? config_this.pulse_length_min
              : pulse_length_unclamped[31 : 0];
    end : find_pulse_length

  // Generate.
  wire logic generated_phases[2];
  generate
    for (genvar i = 0; i < 2; i++) begin : generate_phase
      pwm_generator_generate_pulse_phase #(.PHASE(i))
          generate_phase(.generated(generated_phases[i]),
                         .config_common,
                         .config_this,
                         .pulse_length,
                         .counter_reload(
                             !config_this.single_pulse_per_interrupt &&
                                 new_short_cycle ||
                             new_interrupt_cycle),
                         .clock,
                         .resetn);
    end : generate_phase
  endgenerate
  // There is a clock cycle of delay from when the configuration changes to when
  // the pulse length is updated and the counters become 0.  The enable bit
  // changes at the same time as the configuration.  To prevent generating a
  // pulse for a single clock cycle when the module is just enabled, the enable
  // bit needs to be delayed.
  logic reset_output;
  always_ff @(posedge clock)
    if (!resetn)
      reset_output <= 1'b1;
    else
      reset_output <= !resetn;
  generate
    if (USE_IO_FF) begin : connect_io_ff
      ODDR #(.DDR_CLK_EDGE("SAME_EDGE"),
             .SRTYPE("ASYNC"))
          combine_phases(.Q(generated),
                         .C(clock),
                         .CE(1'b1),
                         .D1(generated_phases[0]),
                         .D2(generated_phases[1]),
                         .R(reset_output),
                         .S(1'b0));
    end : connect_io_ff else begin : connect_ff
      always_ff @(posedge clock or posedge reset_output)
        if (reset_output)
          generated <= 1'b0;
        else
          generated <= generated_phases[0];
    end : connect_ff
  endgenerate
endmodule : pwm_generator_generate_pulse
