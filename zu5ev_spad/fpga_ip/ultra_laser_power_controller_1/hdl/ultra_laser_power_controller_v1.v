
`timescale 1 ns / 1 ps

module ultra_laser_power_controller_v1 #
(
  // Users to add parameters here

  // User parameters ends
  // Do not modify the parameters beyond this line


  // Parameters of Axi Slave Bus Interface s_axi
  parameter integer C_s_axi_DATA_WIDTH	= 32,
  parameter integer C_s_axi_ADDR_WIDTH	= 8,

  // Parameters of Axi Slave Bus Interface s00_axis
  parameter integer C_s00_axis_TDATA_WIDTH	= 32,
  parameter integer C_PIXEL_PER_LINE = 192
)
(
  // Users to add ports here

  // User ports ends
  // Do not modify the ports beyond this line


  // Ports of Axi Slave Bus Interface s_axi
  input wire  s_axi_aclk,
  input wire  s_axi_aresetn,
  input wire [C_s_axi_ADDR_WIDTH-1 : 0] s_axi_awaddr,
  input wire [2 : 0] s_axi_awprot,
  input wire  s_axi_awvalid,
  output wire  s_axi_awready,
  input wire [C_s_axi_DATA_WIDTH-1 : 0] s_axi_wdata,
  input wire [(C_s_axi_DATA_WIDTH/8)-1 : 0] s_axi_wstrb,
  input wire  s_axi_wvalid,
  output wire  s_axi_wready,
  output wire [1 : 0] s_axi_bresp,
  output wire  s_axi_bvalid,
  input wire  s_axi_bready,
  input wire [C_s_axi_ADDR_WIDTH-1 : 0] s_axi_araddr,
  input wire [2 : 0] s_axi_arprot,
  input wire  s_axi_arvalid,
  output wire  s_axi_arready,
  output wire [C_s_axi_DATA_WIDTH-1 : 0] s_axi_rdata,
  output wire [1 : 0] s_axi_rresp,
  output wire  s_axi_rvalid,
  input wire  s_axi_rready,

  // Ports of Axi Slave Bus Interface s00_axis
  input wire  s00_axis_aclk,
  input wire  s00_axis_aresetn,
  output wire  s00_axis_tready,
  input wire [C_s00_axis_TDATA_WIDTH-1 : 0] s00_axis_tdata,
  input wire  s00_axis_tlast,
  input wire  s00_axis_tvalid,

  // low power mask, each bit for one laser channel
  output wire [C_PIXEL_PER_LINE-1:0] m_axis_lpmask_tdata,
  output wire m_axis_lpmask_tvalid,
  input  wire m_axis_lpmask_tready,

  // pixel intensity info for auto power
  output wire [23:0] maxis_ap_pxl_tdata,
  output wire        maxis_ap_pxl_tvalid,
  input  wire        maxis_ap_pxl_tready
);

wire [15:0] threshold;
wire enable;

// Instantiation of Axi Bus Interface s_axi
ultra_laser_power_controller_v1_s_axi # ( 
  .C_S_AXI_DATA_WIDTH(C_s_axi_DATA_WIDTH),
  .C_S_AXI_ADDR_WIDTH(C_s_axi_ADDR_WIDTH)
) ultra_laser_power_controller_v1_s_axi_inst (
  .S_AXI_ACLK(s_axi_aclk),
  .S_AXI_ARESETN(s_axi_aresetn),
  .S_AXI_AWADDR(s_axi_awaddr),
  .S_AXI_AWPROT(s_axi_awprot),
  .S_AXI_AWVALID(s_axi_awvalid),
  .S_AXI_AWREADY(s_axi_awready),
  .S_AXI_WDATA(s_axi_wdata),
  .S_AXI_WSTRB(s_axi_wstrb),
  .S_AXI_WVALID(s_axi_wvalid),
  .S_AXI_WREADY(s_axi_wready),
  .S_AXI_BRESP(s_axi_bresp),
  .S_AXI_BVALID(s_axi_bvalid),
  .S_AXI_BREADY(s_axi_bready),
  .S_AXI_ARADDR(s_axi_araddr),
  .S_AXI_ARPROT(s_axi_arprot),
  .S_AXI_ARVALID(s_axi_arvalid),
  .S_AXI_ARREADY(s_axi_arready),
  .S_AXI_RDATA(s_axi_rdata),
  .S_AXI_RRESP(s_axi_rresp),
  .S_AXI_RVALID(s_axi_rvalid),
  .S_AXI_RREADY(s_axi_rready),
  // config
  .threshold(threshold),
  .enable(enable)
);

raw12_pixel_processor #(
  .C_s_axis_TDATA_WIDTH(C_s00_axis_TDATA_WIDTH),
  .C_PIXEL_PER_LINE(C_PIXEL_PER_LINE)
) pxl_processor_inst (
  // AXIS slave for RAW12 MIPI data
  .s_axis_aclk(s00_axis_aclk),
  .s_axis_aresetn(s00_axis_aresetn),
  .s_axis_tready(s00_axis_tready),
  .s_axis_tdata(s00_axis_tdata),
  .s_axis_tlast(s00_axis_tlast),
  .s_axis_tvalid(s00_axis_tvalid),
  // config
  .threshold(threshold),
  .enable(enable),
  // only work in ranging mode. This is disabled when histgram mode is on.
  .maxis_laser_lpmask(m_axis_lpmask_tdata),
  .maxis_lpmask_tvalid(m_axis_lpmask_tvalid),
  .maxis_lpmask_tready(m_axis_lpmask_tready),
  // Pixel intensity M AXIS
  .maxis_ap_pxl_tdata(maxis_ap_pxl_tdata),
  .maxis_ap_pxl_tvalid(maxis_ap_pxl_tvalid),
  .maxis_ap_pxl_tready(maxis_ap_pxl_tready)
);

endmodule
