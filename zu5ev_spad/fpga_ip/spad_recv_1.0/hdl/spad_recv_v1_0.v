
`timescale 1 ns / 1 ps

  module spad_recv_v1_0 #
  (
    // Users to add parameters here

    // User parameters ends
    // Do not modify the parameters beyond this line


    // Parameters of Axi Slave Bus Interface S_AXI_LITE
    parameter integer C_S_AXI_LITE_DATA_WIDTH	= 32,
    parameter integer C_S_AXI_LITE_ADDR_WIDTH	= 8,
    parameter MIPI_PIXEL_PER_CLOCK = 4,
    parameter TRIGER_PULSE_WIDTH = 25
  )
  (
    // trigger generate
    input wire external_trigger_start,
    output wire f_sync,
    output wire s_sync,
    output wire trg_i,
    output wire pst_trg,
    
    // User ports ends
    // Do not modify the ports beyond this line


    // Ports of Axi Slave Bus Interface S_AXI_LITE
    input wire  s_axi_lite_aclk,
    input wire  s_axi_lite_aresetn,
    input wire [C_S_AXI_LITE_ADDR_WIDTH-1 : 0] s_axi_lite_awaddr,
    input wire [2 : 0] s_axi_lite_awprot,
    input wire  s_axi_lite_awvalid,
    output wire  s_axi_lite_awready,
    input wire [C_S_AXI_LITE_DATA_WIDTH-1 : 0] s_axi_lite_wdata,
    input wire [(C_S_AXI_LITE_DATA_WIDTH/8)-1 : 0] s_axi_lite_wstrb,
    input wire  s_axi_lite_wvalid,
    output wire  s_axi_lite_wready,
    output wire [1 : 0] s_axi_lite_bresp,
    output wire  s_axi_lite_bvalid,
    input wire  s_axi_lite_bready,
    input wire [C_S_AXI_LITE_ADDR_WIDTH-1 : 0] s_axi_lite_araddr,
    input wire [2 : 0] s_axi_lite_arprot,
    input wire  s_axi_lite_arvalid,
    output wire  s_axi_lite_arready,
    output wire [C_S_AXI_LITE_DATA_WIDTH-1 : 0] s_axi_lite_rdata,
    output wire [1 : 0] s_axi_lite_rresp,
    output wire  s_axi_lite_rvalid,
    input wire  s_axi_lite_rready
  );

  wire [7:0] imx459_nr_slot;
  wire [7:0] imx459_nr_trigger;
  wire [15:0] imx459_trigger_interval;
  wire [23:0] imx459_slot_interval;

  wire imx459_sw_trigger_enable;
  wire sw_f_sync;
  wire sw_s_sync;
  wire sw_trg_i;
  wire sw_pst_trg;

  wire sw_frame_trigger;
  wire sw_frame_trigger_enable;
  wire [31:0] sw_frame_trigger_count;

  wire hw_f_sync;
  wire hw_s_sync;
  wire hw_trg_i;
  wire hw_pst_trg;


  (* ASYNC_REG = "TRUE" *) reg ext_trigger_0_r, ext_trigger_1_r;
  always @(posedge s_axi_lite_aclk or negedge s_axi_lite_aresetn) begin
    if (!s_axi_lite_aresetn) begin
      ext_trigger_0_r <= 0;
      ext_trigger_1_r <= 0;
    end
    else begin
      ext_trigger_0_r <= external_trigger_start;
      ext_trigger_1_r <= ext_trigger_0_r;
    end
  end

  spad_recv_v1_0_S_AXI_LITE # ( 
    .C_S_AXI_DATA_WIDTH(C_S_AXI_LITE_DATA_WIDTH),
    .C_S_AXI_ADDR_WIDTH(C_S_AXI_LITE_ADDR_WIDTH)
  ) spad_recv_v1_0_S_AXI_LITE_inst (
    .S_AXI_ACLK(s_axi_lite_aclk),
    .S_AXI_ARESETN(s_axi_lite_aresetn),
    .S_AXI_AWADDR(s_axi_lite_awaddr),
    .S_AXI_AWPROT(s_axi_lite_awprot),
    .S_AXI_AWVALID(s_axi_lite_awvalid),
    .S_AXI_AWREADY(s_axi_lite_awready),
    .S_AXI_WDATA(s_axi_lite_wdata),
    .S_AXI_WSTRB(s_axi_lite_wstrb),
    .S_AXI_WVALID(s_axi_lite_wvalid),
    .S_AXI_WREADY(s_axi_lite_wready),
    .S_AXI_BRESP(s_axi_lite_bresp),
    .S_AXI_BVALID(s_axi_lite_bvalid),
    .S_AXI_BREADY(s_axi_lite_bready),
    .S_AXI_ARADDR(s_axi_lite_araddr),
    .S_AXI_ARPROT(s_axi_lite_arprot),
    .S_AXI_ARVALID(s_axi_lite_arvalid),
    .S_AXI_ARREADY(s_axi_lite_arready),
    .S_AXI_RDATA(s_axi_lite_rdata),
    .S_AXI_RRESP(s_axi_lite_rresp),
    .S_AXI_RVALID(s_axi_lite_rvalid),
    .S_AXI_RREADY(s_axi_lite_rready),

    .sw_f_sync_trigger_en(sw_frame_trigger_enable),
    .sw_f_sync_trigger_count(sw_frame_trigger_count),

    .imx459_nr_slot(imx459_nr_slot),
    .imx459_nr_trigger(imx459_nr_trigger),
    .imx459_trigger_interval(imx459_trigger_interval),
    .imx459_slot_interval(imx459_slot_interval),
    .imx459_sw_trigger_enable(imx459_sw_trigger_enable),
    .imx459_sw_f_sync(sw_f_sync),
    .imx459_sw_s_sync(sw_s_sync),
    .imx459_sw_trg_i(sw_trg_i),
    .imx459_sw_pst_trg(sw_pst_trg)
  );

  // Add user logic here

  rtl_timer rtl_timer_inst (
    .aclk(s_axi_lite_aclk),
    .aresetn(s_axi_lite_aresetn & sw_frame_trigger_enable),
    .timeout_count(sw_frame_trigger_count),
    .pulse(sw_frame_trigger)
  );

  frame_control_generate #(
    .TRIGER_PULSE_WIDTH(TRIGER_PULSE_WIDTH)
  ) frame_control_generate_inst (
    .aclk(s_axi_lite_aclk),
    .aresetn(s_axi_lite_aresetn),

    .external_trigger(ext_trigger_1_r | sw_frame_trigger),

    .nr_slot(imx459_nr_slot),
    .nr_trigger(imx459_nr_trigger),
    .trigger_interval(imx459_trigger_interval),
    .slot_interval(imx459_slot_interval),

    .f_sync(hw_f_sync),
    .s_sync(hw_s_sync),
    .trg_i(hw_trg_i),
    .pst_trg(hw_pst_trg)
  );

  assign f_sync = imx459_sw_trigger_enable ? sw_f_sync : hw_f_sync;
  assign s_sync = imx459_sw_trigger_enable ? sw_s_sync : hw_s_sync;
  assign trg_i = imx459_sw_trigger_enable ? sw_trg_i : hw_trg_i;
  assign pst_trg = imx459_sw_trigger_enable ? sw_pst_trg : hw_pst_trg;
  // User logic ends

  endmodule
