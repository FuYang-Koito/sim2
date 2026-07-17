`timescale 1 ns / 1 ps

  module komodo_ii_mmt_v1_0 #
  (
    // Users to add parameters here

    // User parameters ends
    // Do not modify the parameters beyond this line


    // Parameters of Axi Slave Bus Interface s00_axi
    parameter integer C_s00_axi_DATA_WIDTH	= 32,
    parameter integer C_s00_axi_ADDR_WIDTH	= 10
  )
  (
    // Users to add ports here
    input wire [31:0] encoder_x,
    input wire [31:0] encoder_z,

    output logic [11:0] o_x_drive,
    output logic        o_x_vld,

    output logic [11:0] o_z_drive,
    output logic        o_z_vld,

    output logic [1:0]  quad_id,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 intr_50hz INTERRUPT" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY EDGE_RISING" *)
    output logic        vld_50Hz_int,

    output logic signed [31:0] fr_rst_x_axis,
    output logic signed [31:0] fr_rst_z_axis,
    // User ports ends
    // Do not modify the ports beyond this line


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

  genvar jj;

  logic [39*32-1:0] sig_syn_configs;
  logic [32*64-1:0] flt_coeff_configs;
  logic [32*32-1:0] mmt_configs;
  logic [8*32-1:0] global_configs;

  // global configuration
  wire srst;
  wire mode_sel;
  wire dac_src_sel_ch1;
  wire dac_src_sel_ch2;
  wire [11:0] dac_offset;
  wire [11:0] dac_drv_reg_ch1;
  wire [11:0] dac_drv_reg_ch2;

  wire fr_rst_src_sel_ch1;
  wire fr_rst_src_sel_ch2;
  wire [31:0] sync_fifo_write_ch1;
  wire [31:0] sync_fifo_write_ch2;
  
  wire [4:0] enc_bit_shift_x;
  wire [4:0] enc_bit_shift_z;
  wire [31:0] enc_x_shifted;
  wire [31:0] enc_z_shifted;
  wire [11:0] mmt_enc_x;
  wire [11:0] mmt_enc_z;

  wire [15:0] mmt_fr_rst_x;
  wire [15:0] mmt_fr_rst_z;

  wire [11:0] mmt_x_drive, mmt_z_drive;
  wire mmt_x_vld, mmt_z_vld;

  assign enc_x_shifted = encoder_x >> enc_bit_shift_x;
  assign enc_z_shifted = encoder_z >> enc_bit_shift_z;

  assign mmt_enc_x = enc_x_shifted[11:0];
  assign mmt_enc_z = enc_z_shifted[11:0];


  always @(posedge s00_axi_aclk or negedge s00_axi_aresetn) begin
    if (!s00_axi_aresetn) begin
      o_x_drive <= 12'h0;
      o_x_vld <= 1'b0;
      o_z_drive <= 12'h0;
      o_z_vld <= 1'b0;
      fr_rst_x_axis <= 32'h0;
      fr_rst_z_axis <= 32'h0;
    end
    else if (srst) begin
      o_x_drive <= 12'h0;
      o_x_vld <= 1'b0;
      o_z_drive <= 12'h0;
      o_z_vld <= 1'b0;
      fr_rst_x_axis <= 32'h0;
      fr_rst_z_axis <= 32'h0;
    end
    else begin
      o_x_drive <= dac_src_sel_ch1 ? dac_drv_reg_ch1 : mode_sel ? (ch1_sig_out >>> 4) + dac_offset : mmt_x_drive;
      o_x_vld   <= mode_sel ? sig_gen_vld : mmt_x_vld;
      o_z_drive <= dac_src_sel_ch2 ? dac_drv_reg_ch2 : mode_sel ? (ch2_sig_out >>> 4) + dac_offset : mmt_z_drive;
      o_z_vld   <= mode_sel ? sig_gen_vld : mmt_z_vld;
      fr_rst_x_axis <= fr_rst_src_sel_ch1 ? sync_fifo_write_ch1 : mode_sel ? encoder_x : {{16{mmt_fr_rst_x[15]}},mmt_fr_rst_x};
      fr_rst_z_axis <= fr_rst_src_sel_ch2 ? sync_fifo_write_ch2 : mode_sel ? encoder_z : {{16{mmt_fr_rst_z[15]}},mmt_fr_rst_z};
    end
  end

// Instantiation of Axi Bus Interface s00_axi

  komodo_ii_mmt_v1_0_s00_axi # ( 
    .C_S_AXI_DATA_WIDTH(C_s00_axi_DATA_WIDTH),
    .C_S_AXI_ADDR_WIDTH(C_s00_axi_ADDR_WIDTH)
  ) komodo_ii_mmt_v1_0_s00_axi_inst (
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

    .flt_coeff_configs(flt_coeff_configs),
    .mmt_configs(mmt_configs),
    .sig_syn_configs(sig_syn_configs),
    .global_configs(global_configs)
  );

  // Add user logic here
  logic [1:0]         sig_syn_smpl_rate_sel;
  logic               sig_syn_sig_synth_enb;
  logic [1:0]         sig_syn_waveform_sel;
  logic        [31:0] sig_syn_ch1_nco_freq      [0:5];
  logic signed [19:0] sig_syn_ch1_phase_shift   [0:5];
  logic signed [15:0] sig_syn_ch1_freq_scale    [0:5];
  logic signed [15:0] sig_syn_ch1_output_scale;
  logic        [31:0] sig_syn_ch2_nco_freq      [0:5];
  logic signed [19:0] sig_syn_ch2_phase_shift   [0:5];
  logic signed [15:0] sig_syn_ch2_freq_scale    [0:5];
  logic signed [15:0] sig_syn_ch2_output_scale;
  logic [15:0]        sig_syn_ch1_d_max;
  logic [15:0]        sig_syn_ch1_d_min;
  logic [31:0]        sig_syn_ch1_period;
  logic [31:0]        sig_syn_ch1_offset;
  logic [15:0]        sig_syn_ch2_d_max;
  logic [15:0]        sig_syn_ch2_d_min;
  logic [31:0]        sig_syn_ch2_period;
  logic [31:0]        sig_syn_ch2_offset;

  logic [31:0] sig_syn_config_regs_arr [0:39-1];

  generate
    for (jj = 0; jj < 39; jj = jj + 1) begin
      assign sig_syn_config_regs_arr[jj] = sig_syn_configs[32*jj +: 32];
    end
  endgenerate

  signal_synth_cfg signal_synth_cfg_inst (
    .clk(s00_axi_aclk),
    .rst_n(s00_axi_aresetn),
    .cfg_reg(sig_syn_config_regs_arr),

    .sig_synth_enb(sig_syn_smpl_rate_sel),
    .smpl_rate_sel(sig_syn_sig_synth_enb),
    .waveform_sel(sig_syn_waveform_sel),

    .ch1_nco_freq(sig_syn_ch1_nco_freq),
    .ch1_phase_shift(sig_syn_ch1_phase_shift),
    .ch1_freq_scale(sig_syn_ch1_freq_scale),
    .ch1_output_scale(sig_syn_ch1_output_scale),

    .ch2_nco_freq(sig_syn_ch2_nco_freq),
    .ch2_phase_shift(sig_syn_ch2_phase_shift),
    .ch2_freq_scale(sig_syn_ch2_freq_scale),
    .ch2_output_scale(sig_syn_ch2_output_scale),

    .ch1_d_max(sig_syn_ch1_d_max),
    .ch1_d_min(sig_syn_ch1_d_min),
    .ch1_period(sig_syn_ch1_period),
    .ch1_offset(sig_syn_ch1_offset),

    .ch2_d_max(sig_syn_ch2_d_max),
    .ch2_d_min(sig_syn_ch2_d_min),
    .ch2_period(sig_syn_ch2_period),
    .ch2_offset(sig_syn_ch2_offset)
  );

  signal_synth_top u_signal_synth_top
  (
    .clk          (s00_axi_aclk),
    .rst_n        (s00_axi_aresetn),
    .srst         (srst),

    .smpl_rate_sel(sig_syn_smpl_rate_sel),
    .sig_synth_enb(sig_syn_sig_synth_enb),
    .waveform_sel(sig_syn_waveform_sel),
    .ch1_nco_freq(sig_syn_ch1_nco_freq),
    .ch1_phase_shift(sig_syn_ch1_phase_shift),
    .ch1_freq_scale(sig_syn_ch1_freq_scale),
    .ch1_output_scale(sig_syn_ch1_output_scale),
    .ch2_nco_freq(sig_syn_ch2_nco_freq),
    .ch2_phase_shift(sig_syn_ch2_phase_shift),
    .ch2_freq_scale(sig_syn_ch2_freq_scale),
    .ch2_output_scale(sig_syn_ch2_output_scale),
    .ch1_d_max(sig_syn_ch1_d_max),
    .ch1_d_min(sig_syn_ch1_d_min),
    .ch1_period(sig_syn_ch1_period),
    .ch1_offset(sig_syn_ch1_offset),
    .ch2_d_max(sig_syn_ch2_d_max),
    .ch2_d_min(sig_syn_ch2_d_min),
    .ch2_period(sig_syn_ch2_period),
    .ch2_offset(sig_syn_ch2_offset),

    .sig_gen_vld  (sig_gen_vld),
    .ch1_sig_out  (ch1_sig_out),
    .ch2_sig_out  (ch2_sig_out)
  );

  // MMT 
  mmt_wrapper u_mmt_wrapper
  (
    .clk               (s00_axi_aclk),              //Global clock
    .rst_n             (s00_axi_aresetn),           //Global async reset, active low
    .srst              (srst),                      //SW reset

    .flt_coeff_configs(flt_coeff_configs),
    .mmt_configs(mmt_configs),

    .i_x_encoder_data  (mmt_enc_x),                 //MMT encoder data input [11:0] (X-Axis)
    .i_z_encoder_data  (mmt_enc_z),                 //MMT encoder data input [11:0] (Z-Axis)

    .o_x_drive         (mmt_x_drive),               //MMT to DAC output signal [11:0] (X-Axis)
    .o_x_drive_vld     (mmt_x_vld),                 //X-Axis global valid signal (For both encoder sampling and DAC output)

    .o_z_drive         (mmt_z_drive),               //MMT to DAC output signal [11:0] (Z-Axis)
    .o_z_drive_vld     (mmt_z_vld),                 //Z-Axis global valid signal (For both encoder sampling and DAC output)

    .quad_id           (quad_id),
    .vld_50Hz_int      (vld_50Hz_int),
    
    .fr_rst_x_axis     (mmt_fr_rst_x),
    .fr_rst_z_axis     (mmt_fr_rst_z)
  );


  glb_cfg glb_cfg_inst (
    .clk(s00_axi_aclk),
    .rst_n(s00_axi_aresetn),

    .configs(global_configs),
    
    .srst(srst),
    .mode_sel(mode_sel),

    .dac_src_sel_ch1(dac_src_sel_ch1),
    .dac_src_sel_ch2(dac_src_sel_ch2),

    .dac_offset(dac_offset),

    .dac_drv_reg_ch1(dac_drv_reg_ch1),
    .dac_drv_reg_ch2(dac_drv_reg_ch2),

    .fr_rst_src_sel_ch1(fr_rst_src_sel_ch1),
    .fr_rst_src_sel_ch2(fr_rst_src_sel_ch2),

    .sync_fifo_write_ch1(sync_fifo_write_ch1),
    .sync_fifo_write_ch2(sync_fifo_write_ch2),

    .enc_bit_shift_x(enc_bit_shift_x),
    .enc_bit_shift_z(enc_bit_shift_z)
  );
  // User logic ends

  endmodule
