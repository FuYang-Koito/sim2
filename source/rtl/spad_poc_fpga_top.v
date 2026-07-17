module spad_poc_fpga
(
    input clk_25m,
    input btn_rst,
    input bg2_pin6_nc,
    output wire led_hb,
    output wire vadj_level0,
    output wire vadj_level1,
    output wire vadj_auton,

    input mipi_phy_if_clk_n,
    input mipi_phy_if_clk_p,
    input [3:0] mipi_phy_if_data_n,
    input [3:0] mipi_phy_if_data_p 
);

    wire lite_aclk;
    wire lite_aresetn;
    wire dphy_clk_200M;
    wire rxbyteclkhs;
    wire clkoutphy_out;
    wire system_rst_out;
    wire pll_lock_out;
    wire csirxss_csi_irq;
    wire video_aclk;
    wire video_aresetn;

    wire [7 : 0] csirxss_s_axi_araddr;
    wire csirxss_s_axi_arready;
    wire csirxss_s_axi_arvalid;
    wire [7 : 0] csirxss_s_axi_awaddr;
    wire csirxss_s_axi_awready;
    wire csirxss_s_axi_awvalid;
    wire csirxss_s_axi_bready;
    wire [1 : 0] csirxss_s_axi_bresp;
    wire csirxss_s_axi_bvalid;
    wire [31 : 0] csirxss_s_axi_rdata;
    wire csirxss_s_axi_rready;
    wire [1 : 0] csirxss_s_axi_rresp;
    wire csirxss_s_axi_rvalid;
    wire [31 : 0] csirxss_s_axi_wdata;
    wire csirxss_s_axi_wready;
    wire [3 : 0] csirxss_s_axi_wstrb;
    wire csirxss_s_axi_wvalid;

    (* mark_debug = "TRUE" *) wire [47:0] video_out_tdata;
    (* mark_debug = "TRUE" *) wire [9:0]  video_out_tdest;
    (* mark_debug = "TRUE" *) wire        video_out_tlast;
    (* mark_debug = "TRUE" *) wire        video_out_tready;
    (* mark_debug = "TRUE" *) wire [95:0] video_out_tuser;
    (* mark_debug = "TRUE" *) wire        video_out_tvalid;

    wire clk_200m;
    wire rst_n;

    wire clk_buffered;

    assign dphy_clk_200M = clk_200m;
    assign lite_aclk = clk_200m;
    assign video_aclk = clk_200m;
    assign lite_aresetn = rst_n;
    assign video_aresetn = rst_n;
    
    assign {vadj_level1,vadj_level0} = 2'b01;
    assign vadj_auton = 1'b1;

    BUFGCE #(
       .CE_TYPE("SYNC"),               // ASYNC, HARDSYNC, SYNC
       .IS_CE_INVERTED(1'b0),          // Programmable inversion on CE
       .IS_I_INVERTED(1'b0),           // Programmable inversion on I
       .SIM_DEVICE("ULTRASCALE_PLUS")  // ULTRASCALE, ULTRASCALE_PLUS
    )
    u_BUFGCE (
       .O(clk_buffered),   // 1-bit output: Buffer
       .CE(1'b1), // 1-bit input: Buffer enable
       .I(clk_25m)    // 1-bit input: Buffer
    );

    clk_wiz_0 u_clk_wiz
    (
        .reset(btn_rst), 
        .locked(locked),
        .clk_in1(clk_buffered),
        .clk_out1(clk_200m)
    );

    rstn_sync u_rst_sync
    (
        .clk (clk_200m),
        .arst (~btn_rst),
        .srst (rst_n)
    );

    led_hb #(
        .WIDTH (26)
    ) u_led_hb (
        .clk (clk_200m),
        .rst_n (rst_n),
        .led_hb (led_hb)
    );

    mipi_csi2_rx_subsystem_0 u_mipi_rx (
        .bg2_pin6_nc (bg2_pin6_nc),
        .lite_aclk(lite_aclk),                          // input  wire lite_aclk
        .lite_aresetn(lite_aresetn),                    // input  wire lite_aresetn
        .dphy_clk_200M(dphy_clk_200M),                  // input  wire dphy_clk_200M
        .rxbyteclkhs(rxbyteclkhs),                      // output wire rxbyteclkhs
        .clkoutphy_out(clkoutphy_out),                  // output wire clkoutphy_out
        .system_rst_out(system_rst_out),                // output wire system_rst_out
        .pll_lock_out(pll_lock_out),                    // output wire pll_lock_out
        .csirxss_csi_irq(csirxss_csi_irq),              // output wire csirxss_csi_irq
        .video_aclk(video_aclk),                        // input  wire video_aclk
        .video_aresetn(video_aresetn),                  // input  wire video_aresetn
        .csirxss_s_axi_araddr(8'b0),    // input  wire [7 : 0] csirxss_s_axi_araddr
        .csirxss_s_axi_arready(),  // output wire csirxss_s_axi_arready
        .csirxss_s_axi_arvalid(1'b0),  // input  wire csirxss_s_axi_arvalid
        .csirxss_s_axi_awaddr(8'b0),    // input  wire [7 : 0] csirxss_s_axi_awaddr
        .csirxss_s_axi_awready(),  // output wire csirxss_s_axi_awready
        .csirxss_s_axi_awvalid(8'b0),  // input  wire csirxss_s_axi_awvalid
        .csirxss_s_axi_bready(1'b0),    // input  wire csirxss_s_axi_bready
        .csirxss_s_axi_bresp(),      // output wire [1 : 0] csirxss_s_axi_bresp
        .csirxss_s_axi_bvalid(),    // output wire csirxss_s_axi_bvalid
        .csirxss_s_axi_rdata(),      // output wire [31 : 0] csirxss_s_axi_rdata
        .csirxss_s_axi_rready(1'b0),    // input  wire csirxss_s_axi_rready
        .csirxss_s_axi_rresp(),      // output wire [1 : 0] csirxss_s_axi_rresp
        .csirxss_s_axi_rvalid(),    // output wire csirxss_s_axi_rvalid
        .csirxss_s_axi_wdata(32'b0),      // input  wire [31 : 0] csirxss_s_axi_wdata
        .csirxss_s_axi_wready(),    // output wire csirxss_s_axi_wready
        .csirxss_s_axi_wstrb(4'b0),      // input  wire [3 : 0] csirxss_s_axi_wstrb
        .csirxss_s_axi_wvalid(1'b0),    // input  wire csirxss_s_axi_wvalid
        .video_out_tdata(video_out_tdata),              // output wire [15 : 0] video_out_tdata
        .video_out_tdest(video_out_tdest),              // output wire [9 : 0] video_out_tdest
        .video_out_tlast(video_out_tlast),              // output wire video_out_tlast
        .video_out_tready(1'b1),            // input  wire video_out_tready
        .video_out_tuser(video_out_tuser),              // output wire [95 : 0] video_out_tuser
        .video_out_tvalid(video_out_tvalid),            // output wire video_out_tvalid
        .mipi_phy_if_clk_n(mipi_phy_if_clk_n),          // input  wire mipi_phy_if_clk_n
        .mipi_phy_if_clk_p(mipi_phy_if_clk_p),          // input  wire mipi_phy_if_clk_p
        .mipi_phy_if_data_n(mipi_phy_if_data_n),        // input  wire [3 : 0] mipi_phy_if_data_n
        .mipi_phy_if_data_p(mipi_phy_if_data_p)         // input  wire [3 : 0] mipi_phy_if_data_p     
    );



endmodule
