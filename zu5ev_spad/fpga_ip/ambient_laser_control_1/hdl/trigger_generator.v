`timescale 1ns / 1ps

// Language: Verilog 2001

module trigger_generator (
  input  wire clk,
  input  wire reset_n,
  input  wire f_sync,
  input  wire s_sync,

  input  wire        enable,        // enable rising also reloads config
  input  wire [15:0] period,        // period of each trigger
  input  wire [15:0] start_delay,   // offset from time 0 to rising edge of trigger pulse
  input  wire [15:0] end_delay,     // offset from time 0 to falling edge of trigger pulse
  input  wire [7:0]  trigger_count, // # of trigger per `s_sync`

  output wire trigger,              // output TRG_I
  output wire trigger_enabled
);

// synthesis translate_off
`define SIMULATION
// synthesis translate_on

wire f_sync_s, s_sync_s;
wire reload_enable, new_ssync, end_ssync;
wire slowclock, tmr_ena;

reg [15:0] period_reg, start_delay_reg, end_delay_reg;
reg [7:0]  trigger_i_reg, trigger_count_reg;

wire [15:0] p1_time_counter;
reg  [15:0] time_counter;

reg trigger_out_reg;

assign slowclock = (time_counter == period_reg);
assign tmr_ena = (enable & ~slowclock & ~new_ssync);
assign p1_time_counter = ({16{tmr_ena}} & (time_counter + 1));

always @(posedge clk)
begin
  if (!reset_n)
    time_counter <= 0;
  else
    time_counter <= p1_time_counter; 
end

always @(posedge clk)
begin
  if (!reset_n)
    begin
      trigger_i_reg <= 8'd255;
    end
  else
    begin
      if (new_ssync)
        trigger_i_reg <= 0;
      else if (slowclock && trigger_i_reg < trigger_count_reg)
        trigger_i_reg <= trigger_i_reg + 1;
    end
end

always @(posedge clk)
begin
  if (!reset_n || new_ssync)
    begin
      trigger_out_reg <= 0;
    end
  else
    begin
      if (trigger_i_reg < trigger_count_reg) begin
        if (time_counter == start_delay_reg)
          trigger_out_reg <= 1;
        else if (time_counter == end_delay_reg)
          trigger_out_reg <= 0;
      end
    end
end

always @(posedge clk) begin
  if (!reset_n)
    begin
      period_reg <= 299;
      start_delay_reg <= 10;
      end_delay_reg <= 29;
      trigger_count_reg <= 8;
    end
  else
    begin
      if (reload_enable)
        begin
          period_reg <= period;
          start_delay_reg <= start_delay;
          end_delay_reg <= end_delay;
          trigger_count_reg <= trigger_count;
        end
    end
end

reg enable_s0, s_sync_s_s0;

always @(posedge clk) begin
  if (!reset_n)
    begin
      enable_s0 <= 0;
      s_sync_s_s0 <= 0;
    end
  else
    begin
      enable_s0 <= enable;
      s_sync_s_s0 <= s_sync_s;
    end
end

/// Signal synchronization
`ifdef SIMULATION
  assign f_sync_s = f_sync;
  assign s_sync_s = s_sync;

  reg enable_s1, s_sync_s_s1;
  always @(posedge clk) begin
    enable_s1 <= enable_s0;
    s_sync_s_s1 <= s_sync_s_s0;
  end

  assign reload_enable = ~enable_s1 & enable_s0;
  assign new_ssync = ~s_sync_s_s1 & s_sync_s_s0;
  assign end_ssync = s_sync_s_s1 & ~s_sync_s_s0;
`else
  xpm_cdc_array_single #(
    .DEST_SYNC_FF(2),
    .INIT_SYNC_FF(0),
    .SIM_ASSERT_CHK(0),
    .SRC_INPUT_REG(0),
    .WIDTH(2)
  ) cdc_inst_1 (
    .src_in({f_sync, s_sync}),
    .dest_clk(clk),
    .dest_out({f_sync_s, s_sync_s})
  );

  assign reload_enable = ~enable_s0 & enable;
  assign new_ssync = ~s_sync_s_s0 & s_sync_s;
  assign end_ssync = s_sync_s_s0 & ~s_sync_s;
`endif


assign trigger = trigger_out_reg;

assign trigger_enabled = (trigger_i_reg < trigger_count_reg);

endmodule