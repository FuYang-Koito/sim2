`timescale 1ns / 1ps
`include "pwm_generator_tb_include.svh"

import axi_vip_pkg::*;
import pwm_generator_bfm_1_master_0_0_pkg::*;

module pwm_generator_tb;
  // The registers.
  localparam int unsigned REG_STATUS_BITS = 'h4,
                          REG_STATUS_BITS_ENABLED_ACTUAL_POSITION = 'h0,
                          REG_STATUS_BITS_INTERRUPT_PENDING_POSITION = 'h1,
                          REG_STATUS_BITS_SYNC_OCCURRED_POSITION = 'h4,
                          REG_STATUS_BITS_CAPTURE_OCCURRED_POSITION = 'h8,
                          REG_CAPTURED_WALL_CLOCK = 'h10,
                          REG_LIVE_WALL_CLOCK = 'h20,
                          REG_ACTUAL_DURATION_1 = 'h34,
                          REG_CAPTURE_LAST_EDGE = 'h38,
                          REG_CAPTURE_FIRST_EDGE = 'h48,
                          REG_CAPTURE_COUNT = 'h58,
                          REG_ACKNOWLEDGE_INTERRUPT = 'hdc,
                          REG_CONFIG_BITS = 'he0,
                          REG_CONFIG_BITS_SYNC_SOURCE_POSITION = 'h5,
                          REG_CONFIG_BITS_INTERRUPT_DIVISOR_1_POSITION = 'h8,
                          REG_CONFIG_BITS_SYNC_WALL_CLOCK_SHIFT_POSITION = 'h10,
                          REG_CONFIG_CAPTURE_GLITCH_FILTER = 'he4,
                          REG_PERIOD_NOMINAL_1 = 'hec,
                          REG_SYNC_PHASE_ADD = 'hf0,
                          REG_SYNC_WALL_CLOCK_MULTIPLY = 'hf4,
                          REG_PERIOD_TOLERANCE_LOWER = 'hf8,
                          REG_PERIOD_TOLERANCE_UPPER = 'hfc,
                          REG_CHANNEL_START = 'h100, REG_CHANNEL_SIZE = 'h40,
                          REG_CHANNEL_BITS = 'h0,
                          REG_CHANNEL_PULSE_LENGTH_MIN = 'h4,
                          REG_CHANNEL_PULSE_LENGTH_MAX = 'h8,
                          REG_CHANNEL_PULSE_LENGTH = 'hc,
                          REG_CHANNEL_SHIFT = 'h10;
  localparam bit [31 : 0] REG_CONFIG_BITS_ENABLE_REQUEST = 'h1,
                          REG_CONFIG_BITS_RESET_ON_INTERRUPT_OVERRUN = 'h2,
                          REG_CHANNEL_BITS_CENTER_PULSE = 'h1,
                          REG_CHANNEL_BITS_POLARITY = 'h2,
                          REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT = 'h4,
                          REG_CHANNEL_BITS_ADD_PULSE_LENGTH = 'h8;

  // The clock period.
  localparam realtime CLOCK_PERIOD = 10us;
  // The clock period in units used for the wall clock input.  That is, 2**-16
  // ns.
  localparam bit [45 : 0] WALL_CLOCK_INCREMENT = 'd10_000 << 16;
  localparam int unsigned SHORT_PERIOD_CLOCKS = 1000;

  bit clock = 1'b1;
  bit reset;
  initial begin
    reset <= 1'b0;
    #200ns;
    reset <= 1'b1;
    repeat (5) @(negedge clock)
      ;
  end
  always
    #(0.5 * CLOCK_PERIOD) clock <= ~clock;

  bit [93 : 0] wall_clock = 94'h1379e7c0ef6dedbfaab9f725;
  bit [1 : 0] capture_bits = '0;
  always @(posedge clock) begin
    automatic bit [46 : 0] low_next = wall_clock[45 : 0] + WALL_CLOCK_INCREMENT;
    if (low_next[45 : 16] >= 'd1_000_000_000)
      low_next[45 : 16] -= 'd1_000_000_000;
    wall_clock[45 : 0] = low_next[45 : 0];
    // The module does not use the upper part of the signal.  It is abused in
    // the test bench to contain random bits.  This way we know the lower and
    // upper parts get captured at the same time.
    for (int unsigned i = 46; i < 94; i++) wall_clock[i] = $urandom_range(2);
    capture_bits[0] = $urandom_range(2);
  end

  // Save the wall clock and capture bits together.  It is used to verify that
  // the module saves them at the same clock cycle.
  bit [127 : 0] wall_clock_saved[$];
  always @(posedge clock)
    #1step begin
      // The number of entries kept needs to be enough for the delay since the
      // capture to the test bench finish reading the registers.
      if (wall_clock_saved.size >= 100) wall_clock_saved.pop_front;
      wall_clock_saved.push_back({16'h0, wall_clock, 16'h0, capture_bits});
    end

  wire logic [10 : 0] pwm_out;
  wire logic interrupt_periodic, interrupt_error, sync_out;

  `BD_WRAPPER DUT(.ARESETN(reset),
                  .ACLK(clock),
                  .*);

  pwm_generator_bfm_1_master_0_0_mst_t agent;

  task automatic read_register
      (output logic [31 : 0] data,
       input int unsigned address);
    xil_axi_resp_t resp;
    logic [63 : 0] data_full;
    agent.AXI4LITE_READ_BURST(.addr(address), .prot(3'h0), .data(data_full),
                              .resp(resp));
    assert (resp == XIL_AXI_RESP_OKAY)
    else
      $error("Bad read response %h.", resp);
    data = data_full[31 : 0];
  endtask : read_register
  task automatic write_register
      (input int unsigned address,
       input bit [31 : 0] data);
    xil_axi_resp_t resp;
    agent.AXI4LITE_WRITE_BURST(.addr(address), .prot(3'h0), .data(data),
                               .resp(resp));
    assert (resp == XIL_AXI_RESP_OKAY)
    else
      $error("Bad write response %h.", resp);
    if ($urandom_range(2)) begin
      logic [31 : 0] read_back;
      read_register(read_back, address);
      assert (read_back == (address == REG_ACKNOWLEDGE_INTERRUPT ? '0 : data))
      else
        $error("Read back data do not match.  Expected %h.  Got %h.", data,
               read_back);
    end
  endtask : write_register
  task automatic write_register_channel
      (input int unsigned channel, address,
       input bit [31 : 0] data);
    write_register(REG_CHANNEL_START + REG_CHANNEL_SIZE * channel + address,
                   data);
  endtask : write_register_channel

  // Test for synchronization.
  task automatic expect_period
      (input int unsigned expected_clocks,
       input bit expected_sync_occurred,
       input int unsigned cycles = 2,
       input bit check_capture = 1'b1, check_wall_clock = 1'b0);
    longint cycle_start;
    @(posedge sync_out) cycle_start = $time;
    repeat (cycles) begin : check_single_cycle
      longint cycle_end;
      int unsigned measured_clocks;
      logic [31 : 0] reported_clocks_1, reported_status;
      logic [127 : 0] wall_clock_captured;
      @(posedge sync_out) cycle_end = $time;
      measured_clocks = (cycle_end - cycle_start) / CLOCK_PERIOD;
      read_register(reported_status, REG_STATUS_BITS);
      assert (reported_status[REG_STATUS_BITS_SYNC_OCCURRED_POSITION] ==
              expected_sync_occurred)
      else
        $error("Reported sync status is wrong.  Expected %b.  Reported %h.",
               expected_sync_occurred, reported_status);
      for (int unsigned i = 0; i < 4; i++)
        read_register(wall_clock_captured[32 * i +: 32],
                      REG_CAPTURED_WALL_CLOCK + 4 * i);
      assert (wall_clock_captured inside {wall_clock_saved} &&
              // Vivado does not support simulating the implication operator as
              // of version 2024.1.
              (!check_capture || !expected_sync_occurred ||
               wall_clock_captured[1]) &&
              // The period is 10 ms.  The phase shift is configured to
              // 32'h55985add.  Synchronization should occur 3.346 ms before a
              // multiple of 10 ms.
              (!check_wall_clock ||
               wall_clock_captured[63 : 34] % 'd10_000_000 == 'd6_665_801))
      else
        $error("Captured is wrong.  %h", wall_clock_captured);
      read_register(reported_clocks_1, REG_ACTUAL_DURATION_1);
      assert (reported_clocks_1 == measured_clocks - 1)
      else
        $error("Reported period is wrong.  Measured %d.  Reported %h.",
               measured_clocks, reported_clocks_1);
      assert (measured_clocks == expected_clocks)
      else
        $error("Period is wrong.  Expected %d.  Actual %d.", expected_clocks,
               measured_clocks);
      cycle_start = cycle_end;
    end : check_single_cycle
  endtask : expect_period
  task automatic generate_sync
      (input int unsigned delay_start, delay_following);
    $display("Sync delayed by %d.  Expecting period %d.", delay_start,
             delay_following);
    capture_bits[1] <= 1'b0;
    @(posedge sync_out);
    // The delay is shortened to account for the delay from when the sync input
    // is received to when the sync output is generated.
    repeat (delay_start - 6) @(posedge clock)
      ;
    capture_bits[1] <= 1'b1;
    forever begin
      int unsigned fall_delay = $urandom_range(delay_following - 1, 3);
      repeat (fall_delay) @(posedge clock)
        ;
      capture_bits[1] <= 1'b0;
      repeat (delay_following - fall_delay) @(posedge clock)
        ;
      capture_bits[1] <= 1'b1;
    end
  endtask : generate_sync
  task automatic generate_sync_and_expect_period
      (input int unsigned sync_delay_start, expected_period,
       input bit expected_sync_occurred, check_capture = 1'b1);
    fork
      generate_sync(sync_delay_start, expected_period);
    join_none
    expect_period(.expected_clocks(expected_period),
                  .expected_sync_occurred(expected_sync_occurred),
                  .check_capture(check_capture));
    disable fork;
  endtask : generate_sync_and_expect_period
  task automatic expect_capture_time
      (input int unsigned count, first_edge, last_edge);
    logic [31 : 0] reported_status, reported_count, reported_first_edge,
                   reported_last_edge;
    read_register(reported_last_edge, REG_CAPTURE_LAST_EDGE + 8);
    read_register(reported_status, REG_STATUS_BITS);
    read_register(reported_first_edge, REG_CAPTURE_FIRST_EDGE + 8);
    read_register(reported_count, REG_CAPTURE_COUNT + 8);
    assert (reported_status[REG_STATUS_BITS_CAPTURE_OCCURRED_POSITION + 2] ==
                (count != 0) &&
            reported_count == count && reported_first_edge == first_edge &&
            reported_last_edge == last_edge)
    else
      $error("Captured time is bad.  Got %h %h %h %h.  Expected %h %h %h.",
             reported_status, reported_count, reported_first_edge,
             reported_last_edge, count, first_edge, last_edge);
  endtask : expect_capture_time

  task automatic test_sync;
    localparam int unsigned TOLERANCE_LOWER = 13, TOLERANCE_UPPER = 123,
                            DELAY = 244;

    $display("Testing for sync.");

    write_register(REG_PERIOD_NOMINAL_1, SHORT_PERIOD_CLOCKS - 1);
    write_register(REG_SYNC_PHASE_ADD, 0);
    write_register(REG_CONFIG_BITS,
                   REG_CONFIG_BITS_ENABLE_REQUEST |
                       6 << REG_CONFIG_BITS_SYNC_SOURCE_POSITION);
    write_register(REG_CONFIG_CAPTURE_GLITCH_FILTER + 4, 0);

    // Without tolerance.
    write_register(REG_PERIOD_TOLERANCE_LOWER, 0);
    write_register(REG_PERIOD_TOLERANCE_UPPER, 0);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS - 1,
                                    SHORT_PERIOD_CLOCKS, 1'b0);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS, SHORT_PERIOD_CLOCKS,
                                    1'b1);
    // With sync outside of the range.
    write_register(REG_PERIOD_TOLERANCE_LOWER, TOLERANCE_LOWER);
    write_register(REG_PERIOD_TOLERANCE_UPPER, TOLERANCE_UPPER);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 1,
                                    SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER,
                                    1'b0);
    expect_capture_time(1, SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 2,
                        SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 2);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER + 1,
                                    SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER,
                                    1'b0);
    expect_capture_time(1, 0, 0);
    // With sync inside of the range.
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER,
                                    SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER,
                                    1'b1);
    expect_capture_time(1, SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 1,
                        SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 1);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS, SHORT_PERIOD_CLOCKS,
                                    1'b1);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER,
                                    SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER,
                                    1'b1);
    expect_capture_time(1, SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER - 1,
                        SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER - 1);
    // With glitch filter.
    write_register(REG_CONFIG_CAPTURE_GLITCH_FILTER + 4, 2);
    generate_sync_and_expect_period(SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 2,
                                    SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER,
                                    1'b1);
    expect_capture_time(1, SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 1,
                        SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - 1);
    // With no sync.
    write_register(REG_CONFIG_CAPTURE_GLITCH_FILTER + 4, 0);
    generate_sync_and_expect_period(5 * (SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER),
                                    SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER,
                                    1'b0);
    expect_capture_time(0, 0, 0);
    // With multiple syncs.
    fork
      generate_sync(SHORT_PERIOD_CLOCKS / 4, SHORT_PERIOD_CLOCKS / 4);
    join_none
    expect_period(SHORT_PERIOD_CLOCKS / 4 * 4, 1'b1);
    disable fork;
    expect_capture_time(4, SHORT_PERIOD_CLOCKS / 4 - 1,
                        SHORT_PERIOD_CLOCKS / 4 * 4 - 1);
    // With sync outside of the range due to the delay added.
    write_register(REG_SYNC_PHASE_ADD, DELAY);
    generate_sync_and_expect_period(.sync_delay_start(SHORT_PERIOD_CLOCKS -
                                                      TOLERANCE_LOWER - 1 -
                                                      DELAY),
                                    .expected_period(SHORT_PERIOD_CLOCKS +
                                                     TOLERANCE_UPPER),
                                    .expected_sync_occurred(1'b0),
                                    .check_capture(1'b0));
    generate_sync_and_expect_period(.sync_delay_start(SHORT_PERIOD_CLOCKS +
                                                      TOLERANCE_UPPER + 1 -
                                                      DELAY),
                                    .expected_period(SHORT_PERIOD_CLOCKS +
                                                     TOLERANCE_UPPER),
                                    .expected_sync_occurred(1'b0),
                                    .check_capture(1'b0));
    // With sync inside of the range due to the delay added.
    generate_sync_and_expect_period(
            .sync_delay_start(SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER - DELAY),
            .expected_period(SHORT_PERIOD_CLOCKS - TOLERANCE_LOWER),
            .expected_sync_occurred(1'b1), .check_capture(1'b0));
    generate_sync_and_expect_period(
            .sync_delay_start(SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER - DELAY),
            .expected_period(SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER),
            .expected_sync_occurred(1'b1), .check_capture(1'b0));
    expect_capture_time(1, SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER - DELAY - 1,
                        SHORT_PERIOD_CLOCKS + TOLERANCE_UPPER - DELAY - 1);

    $display("Synchronizing to the wall clock.");
    write_register(REG_SYNC_WALL_CLOCK_MULTIPLY, 32'hd6bf94d6);
    write_register(REG_SYNC_PHASE_ADD, 32'h55985add);
    write_register(REG_CONFIG_BITS,
                   REG_CONFIG_BITS_ENABLE_REQUEST |
                       1 << REG_CONFIG_BITS_SYNC_SOURCE_POSITION |
                       1 << REG_CONFIG_BITS_SYNC_WALL_CLOCK_SHIFT_POSITION);
    // The nominal period is 10 ms.  The upper tolerance is about 1.25% of the
    // nominal period.  The module should lock to the wall clock within about
    // 800 ms.
    #1s;
    // Check for more than 1 s to know that the nanosecond part rolling over
    // does not cause a problem.
    expect_period(.expected_clocks(1000), .expected_sync_occurred(1'b1),
                  .cycles(250), .check_capture(1'b0), .check_wall_clock(1'b1));
  endtask : test_sync

  // This task makes sure that the live wall clock registers are latched at the
  // right time.
  task automatic test_wall_clock_latch;
    axi_ready_gen_t rready_gen = agent.rd_driver.get_rready_gen,
                    bready_gen = agent.wr_driver.get_bready_gen;
    agent.set_nobackpressure_readies;
    $display("Testing for live wall clock registers.");
    write_register(REG_PERIOD_NOMINAL_1, SHORT_PERIOD_CLOCKS - 1);
    write_register(REG_CONFIG_BITS, REG_CONFIG_BITS_ENABLE_REQUEST);
    repeat (1000) begin
      logic [127 : 0] result;
      // Whether there is a delay between the reads is chosen at random.  This
      // way we know that the peripheral latches the data at the correct time.
      if ($urandom_range(2)) begin : read_burst
        for (int unsigned part = 0; part < 4; part++) begin
          axi_transaction request = agent.rd_driver.create_transaction;
          request.set_addr(REG_LIVE_WALL_CLOCK + 4 * part);
          request.set_driver_return_item_policy(XIL_AXI_PAYLOAD_RETURN);
          agent.rd_driver.send(request);
        end
        for (int unsigned part = 0; part < 4; part++) begin
          axi_transaction response;
          agent.rd_driver.wait_rsp(response);
          assert (response.get_rresp(0) == XIL_AXI_RESP_OKAY)
          else
            $error("Bad read response %h.", response);
          result[32 * part +: 32] = response.get_data_block;
        end
      end : read_burst else begin
        // As of version 2024.1, Vivado does not support randsequence.
        for (int unsigned part = 0; part < 4; part++)
          read_register(result[32 * part +: 32],
                        REG_LIVE_WALL_CLOCK + 4 * part);
      end
      assert (result inside {wall_clock_saved})
      else
        $error("Live wall clock is wrong.  %h", result);
    end
    agent.rd_driver.set_rready_gen(rready_gen);
    agent.wr_driver.set_bready_gen(bready_gen);
  endtask : test_wall_clock_latch

  // How the channels are used.
  typedef struct {
    bit [31 : 0] config_bits;
    bit [31 : 0] config_pulse_length_min, config_pulse_length_max;
    bit signed [31 : 0] config_pulse_length, config_shift;
    // The expected number of clock cycles from the sync output to the pulse
    // output.
    int unsigned expected_delay;
    // The expected length of the pulse.
    int unsigned expected_length;
  } channel_test_plan_t;
  localparam channel_test_plan_t
      all_channel_plans[11] =
          '{// When the max is less than the min, the max should be used.
            '{
              config_bits: REG_CHANNEL_BITS_POLARITY |
                               REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT,
              config_pulse_length_min: 1421,
              config_pulse_length_max: 1050,
              config_pulse_length: 1185,
              config_shift: 371,
              expected_delay: 371,
              expected_length: 1050
            },
            // A marker to help with figuring out when a cycle starts and ends.
            '{
              config_bits: 0,
              config_pulse_length_min: 2,
              config_pulse_length_max: 32'hffffffff,
              config_pulse_length: 2,
              config_shift: 0,
              expected_delay: 0,
              expected_length: 2
            },
            // Clamping should work.
            '{
              config_bits: REG_CHANNEL_BITS_POLARITY |
                               REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT,
              config_pulse_length_min: 532,
              config_pulse_length_max: 873,
              config_pulse_length: 1662,
              config_shift: 1063,
              expected_delay: 1063,
              expected_length: 873
            },
            // Adding the pulse length should work with negative numbers.
            '{
              config_bits: REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT,
              config_pulse_length_min: 166,
              config_pulse_length_max: 1900,
              config_pulse_length: -952,
              config_shift: 183,
              expected_delay: 183,
              expected_length: 166
            },
            '{
              config_bits: REG_CHANNEL_BITS_CENTER_PULSE |
                               REG_CHANNEL_BITS_ADD_PULSE_LENGTH,
              config_pulse_length_min: 190,
              config_pulse_length_max: 809,
              config_pulse_length: 1706,
              config_shift: 438,
              expected_delay: 1061,
              expected_length: 754
            },
            // Clamping should work when pulse lengths are added.
            '{
              config_bits: REG_CHANNEL_BITS_POLARITY |
                               REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT,
              config_pulse_length_min: 546,
              config_pulse_length_max: 548,
              config_pulse_length: 1079,
              config_shift: 719,
              expected_delay: 719,
              expected_length: 548
            },
            '{
              config_bits: REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT |
                               REG_CHANNEL_BITS_ADD_PULSE_LENGTH,
              config_pulse_length_min: 598,
              config_pulse_length_max: 2342,
              config_pulse_length: 1318,
              config_shift: 2023,
              expected_delay: 2023,
              expected_length: 2342
            },
            // When the shift is too long, there should be no pulse.
            '{
              config_bits: 1,
              config_pulse_length_min: 2171,
              config_pulse_length_max: 485,
              config_pulse_length: 2102,
              config_shift: 2134,
              expected_delay: 0,
              expected_length: 0
            },
            // A negative pulse length should be clamped.
            '{
              config_bits: REG_CHANNEL_BITS_CENTER_PULSE |
                               REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT,
              config_pulse_length_min: 665,
              config_pulse_length_max: 496,
              config_pulse_length: -439,
              config_shift: 571,
              expected_delay: 1323,
              expected_length: 496
            },
            // A negative shift should result in the pulse being moved in the
            // other way.
            '{
              config_bits: REG_CHANNEL_BITS_CENTER_PULSE,
              config_pulse_length_min: 162,
              config_pulse_length_max: 2165,
              config_pulse_length: 465,
              config_shift: -377,
              expected_delay: 390,
              expected_length: 465
            },
            // Excess shift should result in the pulse being truncated.
            '{
              config_bits: REG_CHANNEL_BITS_POLARITY,
              config_pulse_length_min: 701,
              config_pulse_length_max: 838,
              config_pulse_length: 1176,
              config_shift: -583,
              expected_delay: 0,
              expected_length: 255
            }};

  task automatic set_up_channel
      (input int unsigned index,
       input channel_test_plan_t plan);
    write_register_channel(index, REG_CHANNEL_BITS, plan.config_bits);
    write_register_channel(index, REG_CHANNEL_PULSE_LENGTH_MIN,
                           plan.config_pulse_length_min);
    write_register_channel(index, REG_CHANNEL_PULSE_LENGTH_MAX,
                           plan.config_pulse_length_max);
    write_register_channel(index, REG_CHANNEL_PULSE_LENGTH,
                           plan.config_pulse_length);
    write_register_channel(index, REG_CHANNEL_SHIFT, plan.config_shift);
  endtask : set_up_channel

  wire logic short_period_marker = pwm_out[1];
  task automatic check_channel
      (input int unsigned index,
       input channel_test_plan_t plan,
       input int unsigned interrupt_divisor);
    bit invert = (plan.config_bits & REG_CHANNEL_BITS_POLARITY) != '0,
        interrupt_period_ended = 1'b0,
        single_pulse_expected =
            (plan.config_bits & REG_CHANNEL_BITS_SINGLE_PULSE_PER_INTERRUPT) !=
            '0;
    int unsigned count = 0,
                 count_expected = single_pulse_expected ? 1 : interrupt_divisor;

    // There is a test for generating a single pulse longer than the short
    // period in the interrupt period.  It is skipped unless the interrupt
    // period is long enough.
    if (interrupt_divisor == 1 && plan.expected_delay >= SHORT_PERIOD_CLOCKS)
      return;

    @(negedge sync_out);

    fork
      @(posedge sync_out) interrupt_period_ended = 1'b1;

      while (!interrupt_period_ended) begin : check_single_pulse
        longint unsigned cycle_start;
        int unsigned delay, length;
        cycle_start = $time;
        #0;
        fork
          begin : measure_pulse
            longint pulse_start, pulse_end;
            wait(pwm_out[index] != invert) pulse_start = $time;
            wait(pwm_out[index] == invert) pulse_end = $time;
            delay = (pulse_start - cycle_start) / (0.5 * CLOCK_PERIOD);
            length = (pulse_end - pulse_start) / (0.5 * CLOCK_PERIOD);
          end : measure_pulse
          begin : measure_no_pulse
            if (single_pulse_expected)
              @(negedge sync_out);
            else
              @(posedge short_period_marker);
            delay = 0;
            length = 0;
          end : measure_no_pulse
        join_any
        disable fork;
        wait(short_period_marker);
        if (length != 0) begin
          assert (length == plan.expected_length)
          else
            $error("Pulse length is bad.  Channel %d.  Expected %d.  Got %d.",
                   index, plan.expected_length, length);
          assert (delay == plan.expected_delay)
          else
            $error("Delay is bad.  Channel %d.  Expected %d.  Got %d.", index,
                   plan.expected_delay, delay);
          count++;
        end
      end : check_single_pulse
    join

    if (plan.expected_length != 0) begin
      assert (count == count_expected)
      else
        $error("Number of pulses is bad.  Channel %d.  Expected %d.  Got %d.",
               index, count_expected, count);
    end
  endtask : check_channel

  task automatic test_all_channels
      (input int unsigned interrupt_divisor);
    $display("Testing for the output with an interrupt divisor of %d.",
             interrupt_divisor);
    foreach (all_channel_plans[i])
      set_up_channel(i, all_channel_plans[i]);
    write_register(REG_PERIOD_NOMINAL_1, SHORT_PERIOD_CLOCKS);
    write_register(REG_PERIOD_TOLERANCE_LOWER, 0);
    write_register(REG_PERIOD_TOLERANCE_UPPER, 0);
    write_register(REG_CONFIG_BITS,
                   REG_CONFIG_BITS_ENABLE_REQUEST |
                       interrupt_divisor - 1
                           << REG_CONFIG_BITS_INTERRUPT_DIVISOR_1_POSITION);
    // Check for 2 interrupt cycles to make sure that when the configuration is
    // updated does not make a difference.
    //
    // We want to know that the first interrupt cycle has good pulses.  So the
    // checks for all channels need to start right after the module is enabled.
    // The following code resulted in all forks receiving the number of channels
    // there are as the channel index.  It is probably a bug in Vivado 2024.1.
    // Thus we expanded the forks.
    //
    // foreach (all_channel_plans[i]) fork
    //   check_channel(i);
    // join_none
    // wait fork;
    repeat (2) fork
      check_channel(0, all_channel_plans[0], interrupt_divisor);
      check_channel(1, all_channel_plans[1], interrupt_divisor);
      check_channel(2, all_channel_plans[2], interrupt_divisor);
      check_channel(3, all_channel_plans[3], interrupt_divisor);
      check_channel(4, all_channel_plans[4], interrupt_divisor);
      check_channel(5, all_channel_plans[5], interrupt_divisor);
      check_channel(6, all_channel_plans[6], interrupt_divisor);
      check_channel(7, all_channel_plans[7], interrupt_divisor);
      check_channel(8, all_channel_plans[8], interrupt_divisor);
      check_channel(9, all_channel_plans[9], interrupt_divisor);
      check_channel(10, all_channel_plans[10], interrupt_divisor);
    join
    write_register(REG_CONFIG_BITS, 0);
  endtask : test_all_channels

  task automatic test_interrupt_acknowledge;
    logic [31 : 0] status;
    repeat ($urandom_range(SHORT_PERIOD_CLOCKS - 40)) @(posedge clock)
      ;
    read_register(status, REG_STATUS_BITS);
    assert (interrupt_periodic &&
            status[REG_STATUS_BITS_INTERRUPT_PENDING_POSITION])
    else
      $error("Interrupt is low before acknowledged.");
    write_register(REG_ACKNOWLEDGE_INTERRUPT, 1);
    read_register(status, REG_STATUS_BITS);
    assert (!interrupt_periodic &&
            !status[REG_STATUS_BITS_INTERRUPT_PENDING_POSITION])
    else
      $error("Interrupt is high when acknowledged.");
  endtask : test_interrupt_acknowledge
  // This test should run after the test for the outputs.  It checks that the
  // outputs should be low after an interrupt overrun.  The other test sets up
  // the outputs.
  task automatic test_interrupt;
    logic [31 : 0] status;
    $display("Testing for the interrupt.");
    write_register(REG_CONFIG_BITS, 0);
    write_register(REG_PERIOD_TOLERANCE_LOWER, 0);
    write_register(REG_PERIOD_TOLERANCE_UPPER, 0);
    write_register(REG_CONFIG_BITS, REG_CONFIG_BITS_ENABLE_REQUEST);
    test_interrupt_acknowledge;
    write_register(REG_CONFIG_BITS, 0);
    write_register(REG_CONFIG_BITS,
                   REG_CONFIG_BITS_ENABLE_REQUEST |
                       REG_CONFIG_BITS_RESET_ON_INTERRUPT_OVERRUN);
    test_interrupt_acknowledge;
    @(posedge sync_out);
    read_register(status, REG_STATUS_BITS);
    assert (status[REG_STATUS_BITS_ENABLED_ACTUAL_POSITION] && !interrupt_error)
    else
      $error("There is some error before the interrupt overrun.");
    repeat (SHORT_PERIOD_CLOCKS) @(posedge clock)
      ;
    read_register(status, REG_STATUS_BITS);
    assert (!status[REG_STATUS_BITS_ENABLED_ACTUAL_POSITION] && interrupt_error)
    else
      $error("There is no error after the interrupt overrun.");
    fork
      wait(sync_out || |pwm_out) $error("Output is high when disabled.");
    join_none
    repeat (2 * SHORT_PERIOD_CLOCKS) @(posedge clock)
      ;
    disable fork;
    write_register(REG_CONFIG_BITS, 0);
    write_register(REG_CONFIG_BITS, REG_CONFIG_BITS_ENABLE_REQUEST);
    test_interrupt_acknowledge;
  endtask : test_interrupt

  initial begin
    agent = new ("master vip agent", DUT.`BD_INST_NAME.master_0.inst.IF);
    agent.vif_proxy.set_dummy_drive_type(XIL_AXI_VIF_DRIVE_NONE);
    agent.rd_driver.set_forward_progress_timeout_value(100);
    agent.wr_driver.set_forward_progress_timeout_value(100);
    agent.start_master();

    wait(reset);

    test_sync;
    test_wall_clock_latch;
    test_all_channels(1);
    test_all_channels(3);
    test_interrupt;

    $finish;
  end
endmodule
