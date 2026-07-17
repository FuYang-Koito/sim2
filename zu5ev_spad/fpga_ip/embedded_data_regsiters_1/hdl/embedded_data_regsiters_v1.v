
`timescale 1 ns / 1 ps

	module embedded_data_regsiters_v1 #
	(
		// Users to add parameters here

		// User parameters ends
		// Do not modify the parameters beyond this line


		// Parameters of Axi Slave Bus Interface s_axil
		parameter integer C_s_axil_DATA_WIDTH	= 32,
		parameter integer C_s_axil_ADDR_WIDTH	= 9
	)
	(
		// Users to add ports here

		// User ports ends
		// Do not modify the ports beyond this line
    input  wire        s_axis_ebd_tvalid,
    output wire        s_axis_ebd_tready,
    input  wire        s_axis_ebd_tlast,
    input  wire [31:0] s_axis_ebd_tdata,
    input  wire [3:0]  s_axis_ebd_tkeep,

		// Ports of Axi Slave Bus Interface s_axil
		input wire  s_axil_aclk,
		input wire  s_axil_aresetn,
		input wire [C_s_axil_ADDR_WIDTH-1 : 0] s_axil_awaddr,
		input wire [2 : 0] s_axil_awprot,
		input wire  s_axil_awvalid,
		output wire  s_axil_awready,
		input wire [C_s_axil_DATA_WIDTH-1 : 0] s_axil_wdata,
		input wire [(C_s_axil_DATA_WIDTH/8)-1 : 0] s_axil_wstrb,
		input wire  s_axil_wvalid,
		output wire  s_axil_wready,
		output wire [1 : 0] s_axil_bresp,
		output wire  s_axil_bvalid,
		input wire  s_axil_bready,
		input wire [C_s_axil_ADDR_WIDTH-1 : 0] s_axil_araddr,
		input wire [2 : 0] s_axil_arprot,
		input wire  s_axil_arvalid,
		output wire  s_axil_arready,
		output wire [C_s_axil_DATA_WIDTH-1 : 0] s_axil_rdata,
		output wire [1 : 0] s_axil_rresp,
		output wire  s_axil_rvalid,
		input wire  s_axil_rready
	);
// Instantiation of Axi Bus Interface s_axil
	embedded_data_regsiters_v1_s_axil # ( 
		.C_S_AXI_DATA_WIDTH(C_s_axil_DATA_WIDTH),
		.C_S_AXI_ADDR_WIDTH(C_s_axil_ADDR_WIDTH)
	) embedded_data_regsiters_v1_s_axil_inst (
		.S_AXI_ACLK(s_axil_aclk),
		.S_AXI_ARESETN(s_axil_aresetn),
		.S_AXI_AWADDR(s_axil_awaddr),
		.S_AXI_AWPROT(s_axil_awprot),
		.S_AXI_AWVALID(s_axil_awvalid),
		.S_AXI_AWREADY(s_axil_awready),
		.S_AXI_WDATA(s_axil_wdata),
		.S_AXI_WSTRB(s_axil_wstrb),
		.S_AXI_WVALID(s_axil_wvalid),
		.S_AXI_WREADY(s_axil_wready),
		.S_AXI_BRESP(s_axil_bresp),
		.S_AXI_BVALID(s_axil_bvalid),
		.S_AXI_BREADY(s_axil_bready),
		.S_AXI_ARADDR(s_axil_araddr),
		.S_AXI_ARPROT(s_axil_arprot),
		.S_AXI_ARVALID(s_axil_arvalid),
		.S_AXI_ARREADY(s_axil_arready),
		.S_AXI_RDATA(s_axil_rdata),
		.S_AXI_RRESP(s_axil_rresp),
		.S_AXI_RVALID(s_axil_rvalid),
		.S_AXI_RREADY(s_axil_rready),
    // AXIS Slave
    .s_axis_ebd_tvalid(s_axis_ebd_tvalid),
    .s_axis_ebd_tready(s_axis_ebd_tready),
    .s_axis_ebd_tlast(s_axis_ebd_tlast),
    .s_axis_ebd_tdata(s_axis_ebd_tdata),
    .s_axis_ebd_tkeep(s_axis_ebd_tkeep)
	);

	// Add user logic here

	// User logic ends

	endmodule
