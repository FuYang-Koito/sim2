
`timescale 1 ns / 1 ps

module encoder_merge_top
#(
  parameter TDATA_WIDTH = 64
)
(
  input wire aclk,
  input wire aresetn,

  input wire [9:0] count_per_push,

  // slow clock domain
  input wire enc_push,

  // S_SYNC type select - 0: probe, 1: main
  input wire ssync_sel,

  // same clock domain
  input wire [31:0]  encoder_big,
  input wire         encoder_big_dir,
  input wire [31:0]  encoder_small,
  input wire [93:0]  tsu_timer,
  input wire [189:0] per_push_data,

  input wire s_axis_tvalid,
  output wire s_axis_tready,
  input wire [TDATA_WIDTH-1:0] s_axis_tdata,
  input wire s_axis_tlast,

  output wire m_axis_tvalid,
  input wire m_axis_tready,
  output wire [TDATA_WIDTH-1:0] m_axis_tdata,
  output wire m_axis_tlast
);

  wire enc_push_sync, ssync_sel_sync;
  reg enc_push_d;

  wire [9:0] count_per_push_sync;

  // data_sync #(
  //   .TDATA_WIDTH(1)
  // ) enc_push_cdc_inst (
  //   .aclk(aclk),
  //   .aresetn(aresetn),

  //   .d(enc_push),
  //   .q(enc_push_sync)
  // );

  /// @note we delay the dignal by 8 cycles (200Mhz) cause the per_push_data[..] signal
  ///         is also updated th ssync rising edge, to make it safe to sample it.
  xpm_cdc_single #(
    .DEST_SYNC_FF(8),
    .INIT_SYNC_FF(0),
    .SIM_ASSERT_CHK(0),
    .SRC_INPUT_REG(0)
  ) enc_push_cdc_inst (
    .src_in(enc_push),
    .dest_clk(aclk),
    .dest_out(enc_push_sync)
  );

  xpm_cdc_single #(
    .DEST_SYNC_FF(8),
    .INIT_SYNC_FF(0),
    .SIM_ASSERT_CHK(0),
    .SRC_INPUT_REG(0)
  ) ssync_sel_cdc_inst (
    .src_in(ssync_sel),
    .dest_clk(aclk),
    .dest_out(ssync_sel_sync)
  );

  xpm_cdc_array_single #(
   .DEST_SYNC_FF(4),
   .INIT_SYNC_FF(0),
   .SIM_ASSERT_CHK(0),
   .SRC_INPUT_REG(0),
   .WIDTH(10)
  ) ccdc_inst_1 (
   .dest_out(count_per_push_sync),
   .dest_clk(aclk),
   .src_in(count_per_push)
  );

  wire enc_axis_tvalid;
  wire enc_axis_tready;
  wire [TDATA_WIDTH-1:0] enc_axis_tdata;
  wire enc_axis_tlast;

  wire enc_fifo_axis_tvalid;
  wire enc_fifo_axis_tready;
  wire [TDATA_WIDTH-1:0] enc_fifo_axis_tdata;
  wire enc_fifo_tlast;

  // There were some timing problems.  So I added a register for the encoder
  // data and the direction.
  reg [31 : 0] encoder_combined_d;
  reg encoder_dir_d;
  always @(posedge aclk) begin
    encoder_combined_d <= {~encoder_small[11], encoder_small[10 : 0],
                           ~encoder_big[19], encoder_big[18 : 0]};
    encoder_dir_d <= encoder_big_dir;
  end

  encoder_push encoder_push_inst(.aclk(aclk),
                                 .aresetn(aresetn),
                                 .encoder(encoder_combined_d),
                                 .encoder_dir(encoder_dir_d),
                                 .per_push_data(per_push_data),
                                 .enc_push(enc_push_sync),
                                 // Bits 16 through 45 are nanoseconds.  Bits 46
                                 // through 79 are the low part of seconds.
                                 .tsu_timer(tsu_timer[16 +: 64]),
                                 .count_per_push(count_per_push_sync),
                                 .ssync_sel(ssync_sel_sync),
                                 // M AXIS
                                 .m_axis_tvalid(enc_axis_tvalid),
                                 .m_axis_tready(enc_axis_tready),
                                 .m_axis_tdata(enc_axis_tdata),
                                 .m_axis_tlast(enc_axis_tlast));

  wire [9:0] enc_fifo_wr_data_count_axis;

  xpm_fifo_axis #(
    .CLOCKING_MODE("common_clock"),
    .ECC_MODE("no_ecc"),
    .FIFO_MEMORY_TYPE("auto"),
    .PACKET_FIFO("false"),
    .TDATA_WIDTH(TDATA_WIDTH),
    .FIFO_DEPTH(2048),
    .USE_ADV_FEATURES("1004"),
    .WR_DATA_COUNT_WIDTH(10)
  ) cal_cdc_fifo_inst (
    .s_aclk(aclk),
    .s_aresetn(aresetn),

    .s_axis_tvalid(enc_axis_tvalid),
    .s_axis_tdata(enc_axis_tdata),
    .s_axis_tready(enc_axis_tready),
    .s_axis_tuser(),
    .s_axis_tlast(enc_axis_tlast),

    .m_axis_tvalid(enc_fifo_axis_tvalid),
    .m_axis_tdata(enc_fifo_axis_tdata),
    .m_axis_tready(enc_fifo_axis_tready),
    .m_axis_tuser(),
    .m_axis_tlast(enc_fifo_tlast),

    .wr_data_count_axis(enc_fifo_wr_data_count_axis)
  );


  axis_merge #(
    .TDATA_WIDTH(TDATA_WIDTH),
    .OMIT_S00_TLAST(1)
  ) axis_merge_inst (
    .aclk(aclk),
    .aresetn(aresetn),

    .s00_axis_tvalid(enc_fifo_axis_tvalid),
    .s00_axis_tready(enc_fifo_axis_tready),
    .s00_axis_tdata(enc_fifo_axis_tdata),
    .s00_axis_tlast(enc_fifo_tlast),

    .s01_axis_tvalid(s_axis_tvalid),
    .s01_axis_tready(s_axis_tready),
    .s01_axis_tdata(s_axis_tdata),
    .s01_axis_tlast(s_axis_tlast),

    .m_axis_tvalid(m_axis_tvalid),
    .m_axis_tready(m_axis_tready),
    .m_axis_tdata(m_axis_tdata),
    .m_axis_tlast(m_axis_tlast),
    .m_axis_tid()
  );

endmodule
