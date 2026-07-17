
`timescale 1 ns / 1 ps

module axis_merge
#(
  parameter TDATA_WIDTH = 32,
  parameter OMIT_S00_TLAST = 1
)
(
  input wire aclk,
  input wire aresetn,

  input wire s00_axis_tvalid,
  output reg s00_axis_tready,
  input wire [TDATA_WIDTH-1:0] s00_axis_tdata,
  input wire s00_axis_tlast,

  input wire s01_axis_tvalid,
  output reg s01_axis_tready,
  input wire [TDATA_WIDTH-1:0] s01_axis_tdata,
  input wire s01_axis_tlast,

  output reg m_axis_tvalid,
  input wire m_axis_tready,
  output reg [TDATA_WIDTH-1:0] m_axis_tdata,
  output wire m_axis_tlast,
  output reg m_axis_tid
);

  reg state_r;

  reg m_axis_tlast_internal;
  wire tlast_mask;

  generate
    if (OMIT_S00_TLAST != 0) begin
      assign tlast_mask = state_r == 0 ? 0 : 1;
    end
    else begin
      assign tlast_mask = 1;
    end
  endgenerate

  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= 0;
    end
    else begin
      if (m_axis_tvalid & m_axis_tready & m_axis_tlast_internal) begin
        state_r <= state_r + 1;
      end
    end
  end

  assign m_axis_tlast = tlast_mask & m_axis_tlast_internal;

  always @* begin
    s00_axis_tready = 0;
    s01_axis_tready = 0;

    case (state_r)
      0: begin
        m_axis_tvalid = s00_axis_tvalid;
        m_axis_tlast_internal = s00_axis_tlast;
        m_axis_tdata = s00_axis_tdata;
        m_axis_tid = 0;

        s00_axis_tready = m_axis_tready;
      end

      1: begin
        m_axis_tvalid = s01_axis_tvalid;
        m_axis_tlast_internal = s01_axis_tlast;
        m_axis_tdata = s01_axis_tdata;
        m_axis_tid = 1;

        s01_axis_tready = m_axis_tready;
      end
    endcase
  end
  
endmodule