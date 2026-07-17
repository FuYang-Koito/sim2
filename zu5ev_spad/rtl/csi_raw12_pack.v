`timescale 1ns / 1ps

module csi_raw12_pack
#(
  parameter PIXEL_PER_CLOCK = 4,
  parameter TUSER_WIDTH = 1
)
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire                                  s_axis_tvalid,
  output wire                                 s_axis_tready,
  input wire [12*PIXEL_PER_CLOCK-1:0]         s_axis_tdata,
  input wire                                  s_axis_tlast,
  input wire [9:0]                            s_axis_tdest,
  input wire [TUSER_WIDTH-1:0]                s_axis_tuser,

  output wire                                 m_axis_tvalid,
  input wire                                  m_axis_tready,
  output wire [16*PIXEL_PER_CLOCK-1:0]        m_axis_tdata,
  output wire                                 m_axis_tlast
);

  assign s_axis_tready = m_axis_tready;
  assign m_axis_tvalid = s_axis_tvalid;
  assign m_axis_tlast = s_axis_tlast;

  genvar ii;

  wire [11:0] raw12_array[PIXEL_PER_CLOCK-1:0];
  wire [15:0] pack_array[PIXEL_PER_CLOCK-1:0];
generate
  for (ii = 0; ii < PIXEL_PER_CLOCK; ii = ii + 1) begin
    assign raw12_array[ii] = s_axis_tdata[12*ii +: 12];
    assign pack_array[ii] = {4'h0, raw12_array[ii]};
    // do endian convertion
    assign m_axis_tdata[16*ii +: 16] = {pack_array[ii][15:8], pack_array[ii][7:0]};
  end
endgenerate
  
endmodule