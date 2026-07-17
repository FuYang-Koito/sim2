`timescale 1 ns / 1 ps

// Strip useless bits from MIPI CSI2 Subsystem for ambient data
module csi2_compressed_amb_decode
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire             s_axis_tvalid,
  output wire            s_axis_tready,
  input wire [47:0]      s_axis_tdata,
  input wire             s_axis_tlast,

  output wire            m_axis_tvalid,
  input wire             m_axis_tready,
  output wire [63:0]     m_axis_tdata,
  output wire            m_axis_tlast
);

wire [63:0] reshape_s_axis_tdata;

assign reshape_s_axis_tdata = {
  4'b0, s_axis_tdata[39:32], s_axis_tdata[47:44], 4'b0, s_axis_tdata[31:24], s_axis_tdata[43:40],
  4'b0, s_axis_tdata[15:8], s_axis_tdata[23:20], 4'b0, s_axis_tdata[7:0], s_axis_tdata[19:16]
};

xpm_fifo_axis #(
  .CLOCKING_MODE("common_clock"),
  .ECC_MODE("no_ecc"),
  .FIFO_MEMORY_TYPE("auto"),
  .PACKET_FIFO("false"),
  .TDATA_WIDTH(64),
  .FIFO_DEPTH(256)
) sfifo_inst (
  .s_aclk(axis_aclk),
  .s_aresetn(axis_aresetn),
  .s_axis_tvalid(s_axis_tvalid),
  .s_axis_tdata(reshape_s_axis_tdata),
  .s_axis_tready(s_axis_tready),
  .s_axis_tlast(s_axis_tlast),
  .m_axis_tvalid(m_axis_tvalid),
  .m_axis_tdata(m_axis_tdata),
  .m_axis_tready(m_axis_tready),
  .m_axis_tlast(m_axis_tlast)
);

endmodule