
`timescale 1 ns / 1 ps

module charge_control_v1_0 #
(
  // Parameters of Axi Slave Bus Interface s00_axi
  parameter integer C_s00_axi_DATA_WIDTH	= 32,
  parameter integer C_s00_axi_ADDR_WIDTH	= 17,
  // # of laser channels
  parameter integer LASER_COUNT = 38
)
(
  // Users to add ports here
  input  wire charge_aclk,
  input  wire charge_aresetn,

  input  wire enc_dir,
  input  wire s_sync,
  input  wire trg_i,
  output wire trg_o,

  input wire ssync_select, /// 0: probe, 1: main

  output wire [LASER_COUNT-1:0] charge_signals,

  // power levels for all 24 channels, 5 bits for each laser
  output  wire [LASER_COUNT*5-1:0]  power_level_all,

  // laser column charging enable signals
  output  wire [1:0]  laser_enable,

  // Ports of Axi Slave Bus Interface s00_axi
  input wire  s00_axi_aclk,
  input wire  s00_axi_aresetn,
  input wire [C_s00_axi_ADDR_WIDTH-1 : 0] s00_axi_awaddr,
  input wire [2 : 0] s00_axi_awprot,
  input wire  s00_axi_awvalid,
  output wire  s00_axi_awready,
  input wire [C_s00_axi_DATA_WIDTH-1 : 0] s00_axi_wdata,
  input wire [(C_s00_axi_DATA_WIDTH/8)-1 : 0] s00_axi_wstrb,
  input wire  s00_axi_wvalid,
  output wire  s00_axi_wready,
  output wire [1 : 0] s00_axi_bresp,
  output wire  s00_axi_bvalid,
  input wire  s00_axi_bready,
  input wire [C_s00_axi_ADDR_WIDTH-1 : 0] s00_axi_araddr,
  input wire [2 : 0] s00_axi_arprot,
  input wire  s00_axi_arvalid,
  output wire  s00_axi_arready,
  output wire [C_s00_axi_DATA_WIDTH-1 : 0] s00_axi_rdata,
  output wire [1 : 0] s00_axi_rresp,
  output wire  s00_axi_rvalid,
  input wire  s00_axi_rready
);

localparam MAX_TRG_PULSE_COUNT = 24;
localparam integer ALIGNED_LASER_COUNT = (LASER_COUNT+3)/4*4;

genvar ch;

wire [4:0]  main_trigger_count, probe_trigger_count;
wire [4:0]  main_ref_trigger_count, probe_ref_trigger_count;
wire [63:0] channel_mask;

wire [31:0]            charging_tblmem_dina;
wire [8:0]             charging_tblmem_addra;
wire [LASER_COUNT-1:0] charging_tblmem_wea;

wire [31:0]            ref_chg_tbl_dina;
wire [3:0]             ref_chg_tbl_addra;
wire [LASER_COUNT-1:0] ref_chg_tbl_wea;

wire                   single_laser_ena;
wire                   laser_col_sel;
wire                   auto_power_enabled;
wire [4:0]             fixed_power_level;
wire [4:0]             probing_power_level;

wire [9:0]             max_charging_time;

wire [ALIGNED_LASER_COUNT*8 - 1:0] auto_power_levels;
wire [ALIGNED_LASER_COUNT*8 - 1:0] power_level_clamps;

wire [LASER_COUNT*5-1:0] power_level_comb;
reg  [LASER_COUNT*5-1:0] power_level_comb_reg;

reg ssync_s0;

always @(posedge s00_axi_aclk) begin
  if (!s00_axi_aresetn)
    ssync_s0 <= 1'b0;
  else
    ssync_s0 <= s_sync;
end

always @(posedge s00_axi_aclk) begin
  if (!s00_axi_aresetn)
    power_level_comb_reg <= {LASER_COUNT{5'd5}};
  else
    if (!ssync_s0 && s_sync) begin
      power_level_comb_reg <= power_level_comb;
    end
end

// Instantiation of Axi Bus Interface s00_axi
charge_control_v1_0_s00_axi # ( 
  .C_S_AXI_DATA_WIDTH(C_s00_axi_DATA_WIDTH),
  .C_S_AXI_ADDR_WIDTH(C_s00_axi_ADDR_WIDTH),
  .LASER_COUNT(LASER_COUNT),
  .ALIGNED_LASER_COUNT(ALIGNED_LASER_COUNT)
) charge_control_v1_0_s00_axi_inst (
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

  .charging_tblmem_dina(charging_tblmem_dina),
  .charging_tblmem_addra(charging_tblmem_addra),
  .charging_tblmem_wea(charging_tblmem_wea),

  .ref_chg_tbl_wea(ref_chg_tbl_wea),
  .ref_chg_tbl_addra(ref_chg_tbl_addra),
  .ref_chg_tbl_dina(ref_chg_tbl_dina),

  .max_charging_time(max_charging_time),
  .single_laser_ena(single_laser_ena),
  .laser_col_sel(laser_col_sel),

  .channel_mask(channel_mask),
  .main_trigger_count(main_trigger_count),
  .probe_trigger_count(probe_trigger_count),
  .main_ref_trigger_count(main_ref_trigger_count),
  .probe_ref_trigger_count(probe_ref_trigger_count),
  .power_level(fixed_power_level),
  .probing_power_level(probing_power_level),
  .auto_power_enabled(auto_power_enabled),
  .auto_power_levels(auto_power_levels),
  .power_level_clamps(power_level_clamps)
);

laser_charging_enable laser_chg_ena_inst (
  .ssync_sel(ssync_select),             // 0: probe, 1: main
  .ssync(s_sync),                       // S_SYNC pulse
  .laser_sel(enc_dir),                  // this is determined by mirror sweep direction
  .single_laser_ena(single_laser_ena),  // only single laser column is enabled if this is high
  .col_sel(laser_col_sel),              // take effect when `single_laser_ena == 1`, 
                                        // col_sel = 0 enables left column, otherwise it enables right
  .laser_enable(laser_enable)           // active low
);

/// Charging controls
///  - each instance is used to control 1 charging line
///  - currently support 24 lines
generate
  for (ch = 0; ch < LASER_COUNT; ch = ch + 1)
  begin : laser_ch_ctrls
    wire trg_o;

    wire slow_charge_axis_tvalid;
    wire slow_charge_axis_tready;
    wire [15:0] slow_charge_axis_tdata;

    wire fast_charge_axis_tvalid;
    wire [15:0] fast_charge_axis_tdata;

    wire charge;

    wire [4:0] power_level;
    wire [4:0] power_clamp;
    wire [4:0] next_power_level;

    trg_fsm #(
      .CHARGE_SLOT_WAIT_CYCLE(72),
      .POST_CHARGE_SLOT_WAIT_CYCLE(20),
      .TRG_O_WIDTH(13),
      .MAX_TRG_PULSE_COUNT(24)
    ) trg_fsm_inst (
      .aclk(s00_axi_aclk),
      .aresetn(s00_axi_aresetn),

      .main_trigger_count(main_trigger_count),
      .main_ref_trigger_count(main_ref_trigger_count),
      .probe_trigger_count(probe_trigger_count),
      .probe_ref_trigger_count(probe_ref_trigger_count),
      .mask(channel_mask[ch]),
      .enc_dir(enc_dir),
      /// FIXME(Tracy): uncomment this line to allow real SPAD context switching
      .ssync_select(ssync_select | single_laser_ena),
      // .ssync_select(ssync_select | 1'b1),
      .power_level(power_level),
      .probing_power_level(probing_power_level),
      .max_charging_time(max_charging_time),

      .s_sync(s_sync),
      .trg_i(trg_i),
      .trg_o(trg_o),
      
      .blkmem_wea(charging_tblmem_wea[ch]),
      .blkmem_addra(charging_tblmem_addra),
      .blkmem_dina(charging_tblmem_dina),

      .ref_blkmem_wea(ref_chg_tbl_wea[ch]),
      .ref_blkmem_addra(ref_chg_tbl_addra),
      .ref_blkmem_dina(ref_chg_tbl_dina),

      .m_axis_tvalid(slow_charge_axis_tvalid),
      .m_axis_tready(slow_charge_axis_tready),
      .m_axis_tdata(slow_charge_axis_tdata)
    );

    xpm_cdc_handshake #(
      .WIDTH(16),
      .DEST_EXT_HSK(0)
    ) xpm_cdc_handshake_inst (
      .src_clk(s00_axi_aclk),
      .src_in(slow_charge_axis_tdata),
      .src_send(slow_charge_axis_tvalid),
      .src_rcv(slow_charge_axis_tready),

      .dest_clk(charge_aclk),
      .dest_out(fast_charge_axis_tdata),
      .dest_req(fast_charge_axis_tvalid)
    );

    charge_pulse_generate #(
      .MAX_CHARGE_CYCLE_COUNT(350)
    ) charge_pulse_generate_inst (
      .aclk(charge_aclk),
      .aresetn(charge_aresetn),
      .s_axis_tvalid(fast_charge_axis_tvalid),
      .s_axis_tready(),
      .s_axis_tdata(fast_charge_axis_tdata),
      .charge(charge)
    );

    assign power_clamp = power_level_clamps[ch*8 +: 5];
    assign next_power_level = auto_power_enabled ? auto_power_levels[ch*8 +: 5] : fixed_power_level;
    assign power_level = next_power_level > power_clamp ? power_clamp : next_power_level;

    assign power_level_comb[(ch*5 + 5 - 1) : ch*5] = power_level;

    assign charge_signals[ch] = charge;
  end
endgenerate

assign power_level_all = power_level_comb_reg;

assign trg_o = laser_ch_ctrls[0].trg_o;

endmodule
