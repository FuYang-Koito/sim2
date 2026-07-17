module str_edt_fpga_wrp
(
    input  wire        axis_aclk,
    input  wire        axis_aresetn,

    input  wire        s_axis_tvalid,
    output wire        s_axis_tready,
    input  wire [63:0] s_axis_tdata,
    input  wire        s_axis_tlast,

    output wire        m_axis_tvalid,
    input  wire        m_axis_tready,
    output wire [63:0] m_axis_tdata,
    output wire        m_axis_tlast,
    output wire [4:0]  m_axis_tdest,


    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG EN" *)
    input  wire        s_bram_en,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG DOUT" *)
    output wire [31:0] s_bram_dout,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG DIN" *)
    input  wire [31:0] s_bram_din,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG WE" *)
    input  wire        s_bram_we,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG ADDR" *)
    input  wire [31:0] s_bram_addr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG CLK" *)
    input  wire        s_bram_clk,
    (* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 CFG RST" *)
    input  wire        s_bram_rst,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 intr INTERRUPT" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY EDGE_RISING" *)
    output wire        irq
);
    
    wire [9:0] cfg_addr;
    wire cfg_wr;
    wire cfg_rd;
    wire [31:0] cfg_wrdata;
    wire [31:0] cfg_rddata;

    assign s_bram_dout = cfg_rddata;
    assign cfg_addr = s_bram_addr[9:0];
    assign cfg_wr = s_bram_en & s_bram_we;
    assign cfg_rd = s_bram_en & ~s_bram_we;
    assign cfg_wrdata = s_bram_din;

    str_edt_top #(
        .IN_FIFO_DWIDTH (65),
        .OUT_FIFO_DWIDTH (70)
    ) u_str_edt_top (
        .clk (axis_aclk),
        .rst_n (axis_aresetn),
        .in_fifo_rd (m_axis_tready),
        .in_fifo_empty (~m_axis_tvalid),
        .in_fifo_rddata ({s_axis_tlast,s_axis_tdata}),
        
        .out_fifo_full (~s_axis_tready),
        .out_fifo_wr (s_axis_tvalid),
        .out_fifo_wrdata ({m_axis_tdest,m_axis_tlast,m_axis_tdata}),

        .cfg_addr (cfg_addr),
        .cfg_wr (cfg_wr),
        .cfg_rd (cfg_rd),
        .cfg_wrdata (cfg_wrdata),
        .cfg_rddata (cfg_rddata),

        .interrupt (irq)
    );

endmodule

