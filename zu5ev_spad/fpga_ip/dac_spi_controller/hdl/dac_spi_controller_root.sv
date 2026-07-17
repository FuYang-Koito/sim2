`timescale 1 ns / 1 ps

module dac_spi_controller_root #
(
    // Parameters of Axi Slave Bus Interface S_AXI
    parameter integer C_S_AXI_DATA_WIDTH = 32,
    parameter integer C_S_AXI_ADDR_WIDTH = 5,
    parameter integer C_DAC_CTRL_TYPE = 1
)
(
    // Ports of Axi Slave Bus Interface S_AXI
    input logic  s_axi_aclk,
    input logic  s_axi_aresetn,
    input logic [C_S_AXI_ADDR_WIDTH-1 : 0] s_axi_awaddr,
    input logic [2 : 0] s_axi_awprot,
    input logic  s_axi_awvalid,
    output logic  s_axi_awready,
    input logic [C_S_AXI_DATA_WIDTH-1 : 0] s_axi_wdata,
    input logic [(C_S_AXI_DATA_WIDTH/8)-1 : 0] s_axi_wstrb,
    input logic  s_axi_wvalid,
    output logic  s_axi_wready,
    output logic [1 : 0] s_axi_bresp,
    output logic  s_axi_bvalid,
    input logic  s_axi_bready,
    input logic [C_S_AXI_ADDR_WIDTH-1 : 0] s_axi_araddr,
    input logic [2 : 0] s_axi_arprot,
    input logic  s_axi_arvalid,
    output logic  s_axi_arready,
    output logic [C_S_AXI_DATA_WIDTH-1 : 0] s_axi_rdata,
    output logic [1 : 0] s_axi_rresp,
    output logic  s_axi_rvalid,
    input logic  s_axi_rready,

    // SPI lines
    output logic spi_ss_n,
    output logic spi_sck,
    output logic spi_mosi,

    input logic l_channel_v,
    input logic [15:0] l_channel_d,

    input logic r_channel_v,
    input logic [15:0] r_channel_d
);

    typedef logic signed [15:0] Signal_t;
    typedef logic [23:0] DacCmd_t;

    Stream #(DacCmd_t) dac_cmd[3]();
    Stream #(DacCmd_t) dac_cmd_combined();

    Stream #(Signal_t) signal_l();
    assign signal_l.valid = l_channel_v;
    assign signal_l.data = l_channel_d;

    Stream #(Signal_t) signal_r();
    assign signal_r.valid = r_channel_v;
    assign signal_r.data = r_channel_d;

    Signal #(Signal_t) dac_offset();
    Signal #(Signal_t) offset_slew_rate();

    wire spi_tx_error_occurred;

    // Instantiation of Axi Bus Interface S_AXI
    control_registers # (
        .C_S_AXI_DATA_WIDTH(C_S_AXI_DATA_WIDTH),
        .C_S_AXI_ADDR_WIDTH(C_S_AXI_ADDR_WIDTH)
    ) dac_spi_controller_v1_0_S_AXI_inst (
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

        .dac_cmd(dac_cmd[0]), // SPI commands for DAC from PS
        .dac_offset(dac_offset),
        .offset_slew_rate(offset_slew_rate)
    );

    cmd_generator #(
        .Signal_t(Signal_t),
        .CMD_CODE(8'h31)
    ) cmd_generator_x (
        .reset(~s_axi_aresetn),
        .clock(s_axi_aclk),
        .dac_offset(dac_offset),
        .offset_slew_rate(offset_slew_rate),
        .signal(signal_l),
        .dac_cmd(dac_cmd[1])
    );

    cmd_generator #(
        .Signal_t(Signal_t),
        .CMD_CODE(8'h38)
    ) cmd_generator_z (
        .reset(~s_axi_aresetn),
        .clock(s_axi_aclk),
        .dac_offset(dac_offset),
        .offset_slew_rate(offset_slew_rate),
        .signal(signal_r),
        .dac_cmd(dac_cmd[2])
    );

    stream_combiner #(
        .Signal_t(DacCmd_t),
        .INPUT_COUNT(3)
    ) spi_data_combiner_inst (
        .reset(~s_axi_aresetn),
        .clock(s_axi_aclk),
        .in(dac_cmd),
        .out(dac_cmd_combined)
    );

    dac_spi_master #(
        .WIDTH(16)
    ) dac_spi_master_inst (
        // AXIS slave
        .clk(s_axi_aclk),
        .rst_n(s_axi_aresetn),
        .s_axis_tvalid(dac_cmd_combined.valid),
        .s_axis_tdata(dac_cmd_combined.data[15:0]),
        .s_axis_tready(),  // Normally, internal FIFO should never overflow
        // -- SPI master - 25Mhz
        .spi_cs_n(spi_ss_n),
        .spi_sdi(spi_mosi),
        .spi_sck(spi_sck)
    );

endmodule
