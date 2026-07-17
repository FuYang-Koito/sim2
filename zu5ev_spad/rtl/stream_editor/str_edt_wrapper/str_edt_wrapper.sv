// Top-level of the Stream Editor IP
// Instantiates Input and Output Async FIFOs, AHB to config w/r and str_edt_top

module str_edt_wrapper #(
    parameter IN_FIFO_DWIDTH  = 65,
    parameter OUT_FIFO_DWIDTH = 70
)
(
    // clk and rst
    input axi_rstn,
    input axi_clk, // 200Mhz
    input main_rstn,
    input main_clk, // 200Mhz

    // Input Async FIFO Write interface (connects to AXI slave) - axi_clk
    input  in_fifo_wr,
    input  [IN_FIFO_DWIDTH-1:0] in_fifo_wrdata,
    output in_fifo_full,
    
    // Output Asysn FIFO Read interface (connects to AXI master) - axi_clk
    input  out_fifo_rd,
    output [OUT_FIFO_DWIDTH-1:0] out_fifo_rddata,
    output out_fifo_empty,

    // AHB Slave interface - main_clk (same clock domain as str_edt_top)
    input  ahb_hsel,
    input  ahb_hwrite,
    input  [1:0] ahb_htrans,
    input  [11:0] ahb_haddr,
    input  [31:0] ahb_hwdata,
    input  ahb_hready,
    output ahb_hreadyout,
    output [31:0] ahb_hrdata,

    // Interrupt
    output interrupt
);

    // module connection
    // input AXIS FIFO rd interface
    wire in_fifo_rd;
    wire in_fifo_empty;
    wire [IN_FIFO_DWIDTH-1:0] in_fifo_rddata;

    // output AXIS FIFO wr interface
    wire out_fifo_wr;
    wire out_fifo_full;
    wire [OUT_FIFO_DWIDTH-1:0] out_fifo_wrdata;

    // configuration interface
    wire [9:0] cfg_addr;
    wire cfg_wr;
    wire cfg_rd;
    wire [31:0] cfg_wrdata;
    wire [31:0] cfg_rddata;
    reg  cfg_rdvalid;

    // Output assignment
    assign ahb_hrdata = cfg_rddata; 

    // TODO: modify ahb2cfg or str_edt_top for cfg_rdvalid
    always @ (posedge main_clk, negedge main_rstn)  begin
        if (!main_rstn)
            cfg_rdvalid <= 1'b0;
        else
            cfg_rdvalid <= cfg_rd;
    end

    // Input Async FIFO
    async_fifo #(
        .DSIZE(IN_FIFO_DWIDTH),
        .ASIZE(6),
        .DEPTH(64)
    ) in_fifo (
        .rclk(main_clk),
        .rrst_n(main_rstn),
        .rinc(in_fifo_rd),
        .rdata(in_fifo_rddata),
        .rempty(in_fifo_empty),
        .wclk(axi_clk),
        .wrst_n(axi_rstn),
        .winc(in_fifo_wr),
        .wdata(in_fifo_wrdata),
        .wfull(in_fifo_full),
        .full_level(6'd63),
        .almost_full(),
        .empty_level(6'd0),
        .almost_empty()
    );

    // Output Async FIFO
    async_fifo #(
        .DSIZE(OUT_FIFO_DWIDTH),
        .ASIZE(4),
        .DEPTH(16)
    ) out_fifo (
        .rclk(axi_clk),
        .rrst_n(axi_rstn),
        .rinc(out_fifo_rd),
        .rdata(out_fifo_rddata),
        .rempty(out_fifo_empty),
        .wclk(main_clk),
        .wrst_n(main_rstn),
        .winc(out_fifo_wr),
        .wdata(out_fifo_wrdata), 
        .wfull(out_fifo_full),
        .full_level(4'd15),
        .almost_full(),
        .empty_level(4'd0),
        .almost_empty()
    );

    // AHB to Reg Config interface
    ahb2cfg #(
        .AHB_DWIDTH(32),
        .AHB_AWIDTH(12),
        .CFG_DWIDTH(32),
        .CFG_AWIDTH(10)
    ) u_ahb2cfg (
        .clk(main_clk),
        .rstn(main_rstn),
        .ahb_hsel(ahb_hsel),
        .ahb_hwrite(ahb_hwrite),
        .ahb_htrans(ahb_htrans),
        .ahb_haddr(ahb_haddr),
        .ahb_hwdata(ahb_hwdata),
        .ahb_hready(ahb_hready),
        .ahb_hreadyout(ahb_hreadyout),
        .cfg_wr(cfg_wr),
        .cfg_rd(cfg_rd),
        .cfg_addr(cfg_addr),
        .cfg_wrdata(cfg_wrdata),
        .cfg_rdvalid(cfg_rdvalid)
    );

    // str_edt_top
    str_edt_top #(
        .IN_FIFO_DWIDTH(IN_FIFO_DWIDTH),
        .OUT_FIFO_DWIDTH(OUT_FIFO_DWIDTH)
    ) u_str_edt_top (
        .clk(main_clk),
        .rst_n(main_rstn),
        .in_fifo_rd(in_fifo_rd),
        .in_fifo_empty(in_fifo_empty),
        .in_fifo_rddata(in_fifo_rddata),
        .out_fifo_full(out_fifo_full),
        .out_fifo_wr(out_fifo_wr),
        .out_fifo_wrdata(out_fifo_wrdata),
        .cfg_addr(cfg_addr),
        .cfg_wr(cfg_wr),
        .cfg_rd(cfg_rd),
        .cfg_wrdata(cfg_wrdata),
        .cfg_rddata(cfg_rddata),
        .interrupt(interrupt)
    );


endmodule
