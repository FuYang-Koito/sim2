module abz_counter
    #(parameter int POSITION_WIDTH = 32,
      parameter int TIME_WIDTH = 32,
      parameter int GLITCH_FILTER_THRESHOLD_WIDTH = 6)
    (input logic reset,
     input logic clock,
     // Pulses less than or equal to this many clock cycles are ignored.
     input logic [GLITCH_FILTER_THRESHOLD_WIDTH - 1 : 0]
         glitch_filter_threshold,
     // 4 fewer than the number of steps in a single revolution.  Not supposed
     // to change during operation.
     input logic [POSITION_WIDTH - 1 : 0] ticks_per_rev_4,
     // The modulus to use for the modulo position output.
     input logic [POSITION_WIDTH - 1 : 0] modulo_output_modulus,
     // The number to add to the modulo position output.
     input logic [POSITION_WIDTH - 1 : 0] modulo_output_offset,
     input logic a, b, z,

     output logic signed [POSITION_WIDTH - 1 : 0] within_rev,
     output logic [POSITION_WIDTH - 1 : 0] total_modulo, total, total_without_z,
     // The number of clock cycles between the previous 2 ticks.  It is 2's
     // complement, the sign indicating the direction.  It saturates.  The
     // special case of 0 means the speed should be 0.
     output logic signed [TIME_WIDTH - 1 : 0] clocks_between_ticks,
     // The number of clock cycles from the previous tick till now.
     output logic signed [TIME_WIDTH - 1 : 0] clocks_without_ticks,
     output logic valid,
     // The position is different from the previous clock cycle.
     output logic changing,
     output logic direction);

  // Filter.
  wire struct {
    logic a, b, z;
  } stage_1;
  glitch_filter #(.THRESHOLD_WIDTH(GLITCH_FILTER_THRESHOLD_WIDTH))
      filter_a(.filtered(stage_1.a),
               .raw(a),
               .threshold(glitch_filter_threshold),
               .clock,
               .reset),
      filter_b(.filtered(stage_1.b),
               .raw(b),
               .threshold(glitch_filter_threshold),
               .clock,
               .reset),
      filter_z(.filtered(stage_1.z),
               .raw(z),
               .threshold(glitch_filter_threshold),
               .clock,
               .reset);

  struct {
    // A and B decoded as Gray code.
    logic [1 : 0] decoded, decoded_prev;
    logic z, z_prev;
  } stage_2;
  always_ff @(posedge clock)
    stage_2 <= '{
      decoded: {stage_1.b, stage_1.a ^ stage_1.b},
      decoded_prev: stage_2.decoded,
      // On the first step after the Z pulse, Z may still be high when A or B
      // has changed due to the signals not having a clock.  We only regard Z as
      // valid when A and B are 0.
      z: stage_1.z && !stage_1.a && !stage_1.b,
      z_prev: stage_2.z
    };

  typedef enum { INCREASING, DECREASING } direction_t;

  struct {
    // How many counts to advance by.
    logic signed [POSITION_WIDTH : 0] steps;
    direction_t direction;
    logic z;
  } stage_3;
  always_ff @(posedge clock)
    if (reset)
      stage_3 <= '{direction: INCREASING, default: '0};
    else begin
      stage_3.z <= stage_2.z && !stage_2.z_prev;

      unique case (stage_2.decoded - stage_2.decoded_prev)
        2'b00:
          stage_3.steps <= 0;
        2'b01: begin
          stage_3.steps <= 1;
          stage_3.direction <= INCREASING;
        end
        2'b11: begin
          stage_3.steps <= -1;
          stage_3.direction <= DECREASING;
        end
        2'b10: begin
          // 2 steps occurred at once.  The direction is assumed to be same as
          // previously.  It may be wrong, but the accumulated number will be
          // corrected when we get a Z pulse.
          stage_3.steps[1 : 0] <= 2'd2;
          stage_3.steps[POSITION_WIDTH : 2] <=
              stage_3.direction == INCREASING ? '0 : '1;
        end
      endcase
    end

  struct {
    // The number of ticks within a cycle.  In case some ticks are missed and
    // the total number of ticks per revolution is near the max for the data
    // type we may get overflow.  So we use an extra bit.
    logic signed [POSITION_WIDTH : 0] within_rev;
    // The position last time the Z pulse was encountered.
    logic [POSITION_WIDTH - 1 : 0] full_revolutions;
    // Position that doesn't take into account Z pulses.  For getting speed.
    logic [POSITION_WIDTH - 1 : 0] accum_no_z;
    logic got_z;
    direction_t direction, direction_prev;
    // Time since the last position change.
    logic [TIME_WIDTH - 2 : 0] clocks_without_ticks;
    logic [TIME_WIDTH - 1 : 0] clocks_between_ticks;
    // The position is different from the previous clock cycle.
    logic changing;
  } stage_4;
  wire logic [TIME_WIDTH - 2 : 0] clocks_without_ticks_incr;
  wire logic clocks_without_ticks_overflow;
  logic signed [POSITION_WIDTH - 1 : 0] stage_4_clocks_without_ticks_signed;
  assign {clocks_without_ticks_overflow, clocks_without_ticks_incr} =
      stage_4.clocks_without_ticks + 1;
  always_ff @(posedge clock)
    if (reset) begin
      stage_4.full_revolutions <= '0;
      stage_4.accum_no_z <= '0;
      stage_4.got_z <= 1'b0;
      // `clocks_without_ticks` is set to saturation so that the result read by
      // the CPU becomes 0 meaning invalid.
      stage_4.clocks_without_ticks <= '1;
      stage_4.clocks_between_ticks <= '0;
      stage_4.direction <= INCREASING;
      stage_4.direction_prev <= INCREASING;
      stage_4.changing <= 1'b0;
    end else begin
      stage_4.accum_no_z <= stage_4.accum_no_z + stage_3.steps;
      if (stage_3.z) begin
        stage_4.got_z <= 1'b1;
        unique0 if (stage_4.within_rev >
                    signed'({2'b00, ticks_per_rev_4[POSITION_WIDTH - 1 : 1]}))
          // The compiler generated 2 carry chains when we wrote
          // `full_revolutions + ticks_per_rev_4 + 4`.  We write it the
          // following way so it takes only 1 carry chain.
          stage_4.full_revolutions <=
              {stage_4.full_revolutions[POSITION_WIDTH - 1 : 2], 2'b10} +
              {ticks_per_rev_4[POSITION_WIDTH - 1 : 2], 2'b10};
        else if (stage_4.within_rev <
                 signed'({2'b11, ~ticks_per_rev_4[POSITION_WIDTH - 1 : 1]}))
          stage_4.full_revolutions <=
              {{stage_4.full_revolutions -
                {ticks_per_rev_4[POSITION_WIDTH - 1 : 2],
                 2'b10}}[POSITION_WIDTH - 1 : 2],
               2'b00};
      end
      stage_4.direction <= stage_3.direction;
      if (stage_3.steps != 0) begin
        stage_4.changing <= 1'b1;
        stage_4.direction_prev <= stage_4.direction;
        stage_4.clocks_without_ticks <= 1;
        stage_4.clocks_between_ticks <= stage_4_clocks_without_ticks_signed;
      end else begin
        stage_4.changing <= 1'b0;
        if (!clocks_without_ticks_overflow)
          stage_4.clocks_without_ticks <= clocks_without_ticks_incr;
      end
    end
  always_ff @(posedge clock)
    if (reset || stage_3.z)
      stage_4.within_rev <= '0;
    else
      stage_4.within_rev <= stage_4.within_rev + stage_3.steps;
  always_comb
    if (stage_4.direction != stage_4.direction_prev ||
        clocks_without_ticks_overflow)
      stage_4_clocks_without_ticks_signed = '0;
    else if (stage_4.direction_prev == INCREASING)
      stage_4_clocks_without_ticks_signed = stage_4.clocks_without_ticks;
    else
      stage_4_clocks_without_ticks_signed = -stage_4.clocks_without_ticks;

  struct {
    logic signed [POSITION_WIDTH - 1 : 0] within_rev;
    logic [POSITION_WIDTH - 1 : 0] total, accum_no_z;
    logic got_z;
    logic [TIME_WIDTH - 1 : 0] clocks_without_ticks, clocks_between_ticks;
    // The number to add to the total position to get the modulo position.
    logic [POSITION_WIDTH - 1 : 0] modulo_position_offset;
    // The part of it that is due to the offset provided by the CPU.
    logic [POSITION_WIDTH - 1 : 0] modulo_position_cpu_offset_prev;
    logic changing;
    direction_t direction;
  } stage_5;
  wire logic [POSITION_WIDTH - 1 : 0]
      total_next =
          stage_4.full_revolutions + stage_4.within_rev[POSITION_WIDTH - 1 : 0],
      total_modulo_temp = total_next + stage_5.modulo_position_offset;
  always_ff @(posedge clock)
    if (reset)
      stage_5 <= '{direction: INCREASING, default: '0};
    else
      stage_5 <= '{
        within_rev: stage_4.within_rev[POSITION_WIDTH - 1 : 0],
        total: total_next,
        accum_no_z: stage_4.accum_no_z,
        got_z: stage_4.got_z,
        clocks_without_ticks: stage_4_clocks_without_ticks_signed,
        clocks_between_ticks: stage_4.clocks_between_ticks,
        modulo_position_offset:
            modulo_output_offset - stage_5.modulo_position_cpu_offset_prev +
                ({total_modulo_temp -
                  modulo_output_modulus}[POSITION_WIDTH - 1] == 1'b0
                     ? stage_5.modulo_position_offset - modulo_output_modulus
                 : total_modulo_temp[POSITION_WIDTH - 1] == 1'b0
                     ? stage_5.modulo_position_offset
                     : stage_5.modulo_position_offset + modulo_output_modulus),
        modulo_position_cpu_offset_prev: modulo_output_offset,
        changing: stage_4.changing,
        direction: stage_4.direction
      };

  assign within_rev = stage_5.within_rev,
         total_modulo = stage_5.total + stage_5.modulo_position_offset,
         total = stage_5.total,
         total_without_z = stage_5.accum_no_z,
         clocks_between_ticks = stage_5.clocks_between_ticks,
         clocks_without_ticks = stage_5.clocks_without_ticks,
         valid = stage_5.got_z,
         changing = stage_5.changing,
         direction = stage_5.direction == DECREASING;
endmodule : abz_counter

// The input needs to stay the same longer than some clock cycles for the output
// to change.
module glitch_filter
    #(parameter int THRESHOLD_WIDTH = 1)
    (output logic filtered,
     input logic raw,
     input logic [THRESHOLD_WIDTH - 1 : 0] threshold,
     input logic clock, reset);
  logic input_prev;
  logic [THRESHOLD_WIDTH - 1 : 0] since_change;
  always_ff @(posedge clock)
    if (reset) begin
      since_change = '0;
      filtered = 1'b0;
      input_prev = 1'b0;
    end else begin
      since_change = input_prev != raw    ? '0
                     : since_change == '1 ? '1
                                          : since_change + 'd1;
      if (since_change >= threshold) filtered = raw;
      input_prev = raw;
    end
endmodule : glitch_filter
