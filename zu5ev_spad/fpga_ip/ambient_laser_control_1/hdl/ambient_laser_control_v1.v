
`timescale 1 ns / 1 ps

module ambient_laser_control_v1 #
(
  // Parameters of Axi Slave Bus Interface s_axi
  parameter integer C_s_axi_DATA_WIDTH	= 32,
  parameter integer C_s_axi_ADDR_WIDTH	= 8,
  parameter integer CHARGE_SIGNAL_WIDTH = 38
)
(
  input wire charge_aclk,
  input wire charge_aresetn,

  input wire s_sync,
  input wire s_sync_sel,

  input wire enc_dir,
  
  output wire trg_o,
  output wire [CHARGE_SIGNAL_WIDTH-1:0] charge_signals,

  output  wire [1:0]  laser_enable,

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
  input wire  s_axi_rready
);

wire charge, trg_i;

wire        slow_charge_axis_tvalid;
wire        slow_charge_axis_tready;
wire [15:0] slow_charge_axis_tdata;
wire        fast_charge_axis_tvalid;
wire [15:0] fast_charge_axis_tdata;

wire        enable;
wire [15:0] period, start_delay, end_delay;
wire [7:0]  trigger_count;

wire charge_enable;
wire [15:0] charge_time;
wire [15:0] charge_period;
wire [7:0]  trg_o_width;

reg s_sync_s0;
wire s_sync_int, chg_ssync;

always @(posedge s_axi_aclk) begin
  if (s_axi_aresetn == 0)
    s_sync_s0 <= 0;
  else
    s_sync_s0 <= s_sync;
end

// assign s_sync_int = s_sync_s0 & ~s_sync_sel;
assign s_sync_int = s_sync_s0;

// Instantiation of Axi Bus Interface s_axi
ambient_laser_control_v1_s_axi # ( 
  .C_S_AXI_DATA_WIDTH(C_s_axi_DATA_WIDTH),
  .C_S_AXI_ADDR_WIDTH(C_s_axi_ADDR_WIDTH)
) ambient_laser_control_v1_s_axi_inst (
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
  // user signals
  // charge control config & control
  .charge_enable(charge_enable),
  .charge_time(charge_time),
  .charge_period(charge_period),
  .trg_o_width(trg_o_width),
  // trigger generator config & control
  .enable(enable),
  .period(period),
  .start_delay(start_delay),
  .end_delay(end_delay),
  .trigger_count(trigger_count)
);

trigger_generator trg_i_inst (
  .clk(s_axi_aclk),
  .reset_n(s_axi_aresetn),
  .f_sync(1'b0),
  .s_sync(s_sync_int),
  .enable(enable),
  .period(period),
  .start_delay(start_delay),
  .end_delay(end_delay),
  .trigger_count(trigger_count),
  .trigger(trg_i),
  .trigger_enabled(chg_ssync)
);

charge_control charge_inst (
  .aclk(s_axi_aclk),
  .aresetn(s_axi_aresetn),
  // config & control
  .charge_time(charge_time),
  .period(charge_period),
  .trg_o_width(trg_o_width),
  .enable(charge_enable),
  // trigger signals
  .trg_i(trg_i),
  .trg_o(trg_o),
  // CDC to charge pulse gen
  .m_axis_tvalid(slow_charge_axis_tvalid),
  .m_axis_tready(slow_charge_axis_tready),
  .m_axis_tdata(slow_charge_axis_tdata)
);

xpm_cdc_handshake #(
  .WIDTH(16),
  .DEST_EXT_HSK(0)
) xpm_cdc_handshake_inst (
  .src_clk(s_axi_aclk),
  .src_in(slow_charge_axis_tdata),
  .src_send(slow_charge_axis_tvalid),
  .src_rcv(slow_charge_axis_tready),
  .dest_clk(charge_aclk),
  .dest_out(fast_charge_axis_tdata),
  .dest_req(fast_charge_axis_tvalid)
);

charge_pulse_generate #(
  .MAX_CHARGE_CYCLE_COUNT(250)
) charge_pulse_generate_inst (
  .aclk(charge_aclk),
  .aresetn(charge_aresetn),
  .s_axis_tvalid(fast_charge_axis_tvalid),
  .s_axis_tready(),
  .s_axis_tdata(fast_charge_axis_tdata),
  .charge(charge)
);

laser_charging_enable laser_chg_ena_inst (
  .ssync_sel(s_sync_sel),
  .ssync(chg_ssync),
  .laser_sel(enc_dir),
  .laser_enable(laser_enable)
);

assign charge_signals = {(CHARGE_SIGNAL_WIDTH){charge}};

endmodule
