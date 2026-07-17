`timescale 1 ns / 1 ps

// Strip useless bits from MIPI CSI2 Subsystem for ambient data
module csi2_amb_raw_data_strip
#(
  parameter PIXEL_PER_CLOCK = 4
)
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire                          s_axis_tvalid,
  output wire                         s_axis_tready,
  input wire [12*PIXEL_PER_CLOCK-1:0] s_axis_tdata,
  input wire                          s_axis_tlast,

  output wire                          m_axis_tvalid,
  input wire                           m_axis_tready,
  output wire [8*PIXEL_PER_CLOCK-1:0]  m_axis_tdata,
  output wire                          m_axis_tlast
);

wire [8*PIXEL_PER_CLOCK-1:0] strip_s_axis_tdata;

generate
  genvar i;

  for (i = 0; i < PIXEL_PER_CLOCK; i = i + 1)
  begin : reshaped
    assign strip_s_axis_tdata[i*8 +: 8] = s_axis_tdata[12 * (i + 1) - 1 -: 8];
  end
endgenerate

xpm_fifo_axis #(
  .CLOCKING_MODE("common_clock"),
  .ECC_MODE("no_ecc"),
  .FIFO_MEMORY_TYPE("auto"),
  .PACKET_FIFO("false"),
  .TDATA_WIDTH(8*PIXEL_PER_CLOCK),
  .FIFO_DEPTH(512)
) sfifo_inst (
  .s_aclk(axis_aclk),
  .s_aresetn(axis_aresetn),
  .s_axis_tvalid(s_axis_tvalid),
  .s_axis_tdata(strip_s_axis_tdata),
  .s_axis_tready(s_axis_tready),
  .s_axis_tlast(s_axis_tlast),
  .m_axis_tvalid(m_axis_tvalid),
  .m_axis_tdata(m_axis_tdata),
  .m_axis_tready(m_axis_tready),
  .m_axis_tlast(m_axis_tlast)
);

endmodule