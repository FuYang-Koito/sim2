`timescale 1 ns / 1 ps

// Strip useless bits from MIPI CSI2 Subsystem for ambient data
module csi2_amb_width_padding
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire             s_axis_tvalid,
  output wire            s_axis_tready,
  input wire [95:0]      s_axis_tdata,
  input wire             s_axis_tlast,

  output wire            m_axis_tvalid,
  input wire             m_axis_tready,
  output wire [127:0]    m_axis_tdata,
  output wire            m_axis_tlast
);

generate
  genvar i;

  for (i = 0; i < 4; i = i + 1)
  begin : reshaped
    wire [23:0] ambv;
    assign ambv = s_axis_tdata[24 * i +: 24];
    // assign m_axis_tdata[i*32 +: 32] = { 10'd0, ambv[15:10], ambv[3:0], ambv[23:16], ambv[7:4] };
    assign m_axis_tdata[i*32 +: 32] = {8'b0, ambv[15:8], ambv[23:20],  ambv[7:0], ambv[19:16]};
  end
endgenerate

assign m_axis_tvalid = s_axis_tvalid;
assign m_axis_tlast = s_axis_tlast;
assign s_axis_tready = m_axis_tready;

endmodule