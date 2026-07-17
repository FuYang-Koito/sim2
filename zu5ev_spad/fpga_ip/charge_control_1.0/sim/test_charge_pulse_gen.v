
`timescale 1 ns / 1 ps


module test_charge_pulse_gen
(
);

  // generate clock
  reg clk, rst_n;
  reg clk_slow;

  always begin
    clk = 1; #1;
    clk = 0; #1;
  end

  always begin
    clk_slow = 1; #5;
    clk_slow = 0; #5;
  end

  initial begin
    rst_n = 0;
    #100;
    rst_n = 1;
  end


  reg trg_i;
  reg s_sync;

  always begin
    trg_i = 0;
    s_sync = 0; #100;
    s_sync = 1; #400;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    trg_i = 1; #125;
    trg_i = 0; #2000;
    #500;
    s_sync = 0; #6000;
  end

  genvar kk;

  localparam MAX_TRG_PULSE_COUNT = 24;

  wire trg_o;
  wire [16*MAX_TRG_PULSE_COUNT-1:0] charge_count_arr;

  wire slow_charge_axis_tvalid;
  wire slow_charge_axis_tready;
  wire [15:0] slow_charge_axis_tdata;

  wire fast_charge_axis_tvalid;
  wire [15:0] fast_charge_axis_tdata;

  wire charge;

  for (kk = 0; kk < MAX_TRG_PULSE_COUNT; kk = kk + 1) begin
    assign charge_count_arr[16*kk +: 16] = 100 + 50 * kk;
  end

  trg_fsm #(
    .CHARGE_SLOT_WAIT_CYCLE(72),
    .POST_CHARGE_SLOT_WAIT_CYCLE(20),
    .TRG_O_WIDTH(13),
    .MAX_TRG_PULSE_COUNT(24)
  ) trg_fsm_inst (
    .aclk(clk_slow),
    .aresetn(rst_n),

    .valid_trg_count(8),

    .s_sync(s_sync),
    .trg_i(trg_i),
    .trg_o(trg_o),
    .charge_count_arr(charge_count_arr),

    .m_axis_tvalid(slow_charge_axis_tvalid),
    .m_axis_tready(slow_charge_axis_tready),
    .m_axis_tdata(slow_charge_axis_tdata)
  );


  xpm_cdc_handshake #(
    .WIDTH(16),
    .DEST_EXT_HSK(0)
  ) xpm_cdc_handshake_inst (
    .src_clk(clk_slow),
    .src_in(slow_charge_axis_tdata),
    .src_send(slow_charge_axis_tvalid),
    .src_rcv(slow_charge_axis_tready),

    .dest_clk(clk),
    .dest_out(fast_charge_axis_tdata),
    .dest_req(fast_charge_axis_tvalid)
  );


  charge_pulse_generate #(
    .MAX_CHARGE_CYCLE_COUNT(350)
  ) charge_pulse_generate_inst (
    .aclk(clk),
    .aresetn(rst_n),

    .s_axis_tvalid(fast_charge_axis_tvalid),
    .s_axis_tready(),
    .s_axis_tdata(fast_charge_axis_tdata),

    .charge(charge)
  );
  
endmodule