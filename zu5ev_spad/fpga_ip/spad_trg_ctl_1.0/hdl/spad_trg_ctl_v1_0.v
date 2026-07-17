
`timescale 1 ns / 1 ps

module spad_trg_ctl_v1_0 #(
  // Parameters of Axi Slave Bus Interface s00_axi
  parameter integer C_s00_axi_DATA_WIDTH = 32,
  parameter integer C_s00_axi_ADDR_WIDTH = 8
) (
  // Users to add ports here
  input wire [31:0] i_enc,
  input wire        i_direction,
  input wire        i_comrdy,

  output wire       o_enc_push,

  output wire       o_f_sync,
  output wire       o_s_sync,
  output wire       o_trg,
  output wire       o_pst_trg,
  output wire [3:0] o_sel,

  output wire [11:0] o_fireid,
  output wire        o_ssync_sel,

  output wire [9:0] mst_enc_count_per_push,
  // User ports ends

  // Ports of Axi Slave Bus Interface s00_axi
  input wire s00_axi_aclk,
  input wire s00_axi_aresetn,
  input wire [C_s00_axi_ADDR_WIDTH-1 : 0] s00_axi_awaddr,
  input wire [2 : 0] s00_axi_awprot,
  input wire s00_axi_awvalid,
  output wire s00_axi_awready,
  input wire [C_s00_axi_DATA_WIDTH-1 : 0] s00_axi_wdata,
  input wire [(C_s00_axi_DATA_WIDTH/8)-1 : 0] s00_axi_wstrb,
  input wire s00_axi_wvalid,
  output wire s00_axi_wready,
  output wire [1 : 0] s00_axi_bresp,
  output wire s00_axi_bvalid,
  input wire s00_axi_bready,
  input wire [C_s00_axi_ADDR_WIDTH-1 : 0] s00_axi_araddr,
  input wire [2 : 0] s00_axi_arprot,
  input wire s00_axi_arvalid,
  output wire s00_axi_arready,
  output wire [C_s00_axi_DATA_WIDTH-1 : 0] s00_axi_rdata,
  output wire [1 : 0] s00_axi_rresp,
  output wire s00_axi_rvalid,
  input wire s00_axi_rready
);

  wire [ 7:0] lut_idx;
  wire [31:0] lut_rdata;

  wire [15:0] enc_inc, roi_enc_inc;
  wire [31:0] enc_lower_boundary, roi_enc_lb;
  wire [31:0] enc_upper_boundary, roi_enc_ub;
  wire [31:0] roi_enc_span;
  wire roi_enable;

  wire [4:0] prob_trig_count;

  wire [13:0] ssync_count;

  wire sync_gen_enb;
  wire sw_f_sync;
  wire enc_pos_chk;
  wire dir_invert;

  // Instantiation of Axi Bus Interface s00_axi
  spad_trg_ctl_v1_0_s00_axi #(
    .C_S_AXI_DATA_WIDTH(C_s00_axi_DATA_WIDTH),
    .C_S_AXI_ADDR_WIDTH(C_s00_axi_ADDR_WIDTH)
  ) spad_trg_ctl_v1_0_s00_axi_inst (
    .S_AXI_ACLK(s00_axi_aclk),
    .S_AXI_ARESETN(s00_axi_aresetn),
    .S_AXI_AWADDR(s00_axi_awaddr),
    .S_AXI_AWPROT(s00_axi_awprot),
    .S_AXI_AWVALID(s00_axi_awvalid),
    .S_AXI_AWREADY(s00_axi_awready),
    .S_AXI_WDATA(s00_axi_wdata),
    .S_AXI_WSTRB(s00_axi_wstrb),
    .S_AXI_WVALID(s00_axi_wvalid),
    .S_AXI_WREADY(s00_axi_wready),
    .S_AXI_BRESP(s00_axi_bresp),
    .S_AXI_BVALID(s00_axi_bvalid),
    .S_AXI_BREADY(s00_axi_bready),
    .S_AXI_ARADDR(s00_axi_araddr),
    .S_AXI_ARPROT(s00_axi_arprot),
    .S_AXI_ARVALID(s00_axi_arvalid),
    .S_AXI_ARREADY(s00_axi_arready),
    .S_AXI_RDATA(s00_axi_rdata),
    .S_AXI_RRESP(s00_axi_rresp),
    .S_AXI_RVALID(s00_axi_rvalid),
    .S_AXI_RREADY(s00_axi_rready),

    .f_sync(o_f_sync),
    .s_sync(o_s_sync),
    .ssync_count(ssync_count),
    .enc(i_enc),
    .direction(i_direction),

    .roi_enc_inc(roi_enc_inc),
    .roi_enc_lb(roi_enc_lb),
    .roi_enc_ub(roi_enc_ub),
    .roi_enc_span(roi_enc_span),
    .roi_enable(roi_enable),

    .lut_idx(lut_idx),
    .lut_data(lut_rdata),
    .sync_gen_enb(sync_gen_enb),
    .sw_f_sync(sw_f_sync),
    .enc_pos_chk(enc_pos_chk),
    .dir_invert(dir_invert),
    .enc_inc(enc_inc),
    .enc_lower_boundary(enc_lower_boundary),
    .enc_upper_boundary(enc_upper_boundary),
    .prob_trig_count(prob_trig_count),

    .mst_enc_count_per_push(mst_enc_count_per_push)
  );

  // Add user logic here
  sync_gen_fsm u_sync_gen (
    .clk(s00_axi_aclk),
    .rst_n(s00_axi_aresetn),

    .sync_gen_enb(sync_gen_enb),
    .enc_pos_chk(enc_pos_chk),
    .dir_invert(dir_invert),

    .i_comrdy(i_comrdy),
    .i_enc(i_enc),
    .i_direction(i_direction),
    .enc_inc(enc_inc),
    .enc_lower_boundary(enc_lower_boundary),
    .enc_upper_boundary(enc_upper_boundary),

    .lut_idx(lut_idx),
    .lut_rdata(lut_rdata),

    .roi_enc_inc(roi_enc_inc),
    .roi_enc_lb(roi_enc_lb),
    .roi_enc_ub(roi_enc_ub),
    .roi_enc_span(roi_enc_span),
    .roi_enable(roi_enable),

    .prob_trig_count(prob_trig_count),

    .sw_f_sync(sw_f_sync),

    .o_enc_push(o_enc_push),
    .o_f_sync(o_f_sync),
    .o_s_sync(o_s_sync),
    .o_trg(o_trg),
    .o_pst_trg(o_pst_trg),
    .o_sel(o_sel),
    .o_fireid(o_fireid),
    .o_ssync_cnt(ssync_count)
  );

  assign o_ssync_sel = o_fireid[0];

  // User logic ends

endmodule
