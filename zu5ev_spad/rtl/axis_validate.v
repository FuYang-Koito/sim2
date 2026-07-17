`timescale 1ns / 1ps

module axis_validate
(
  input wire m_axis_aclk,
  input wire m_axis_aresetn,

  output wire m_axis_tvalid,
  input wire m_axis_tready,

  output wire [63:0] m_axis_tdata,
  output wire m_axis_tlast
);

  reg m_axis_tvalid_r;
  reg [7:0] m_axis_tdata_r [7:0];
  reg m_axis_tlast_r;

  reg [6:0] counter_r;

  genvar jj;
  integer ii;

  assign m_axis_tvalid = m_axis_tvalid_r;
  assign m_axis_tlast = m_axis_tlast_r;
generate
  for (jj = 0; jj < 8; jj = jj + 1) begin
    assign m_axis_tdata[8*jj +: 8] = m_axis_tdata_r[jj];
  end
endgenerate


  always @(posedge m_axis_aclk) begin
    if (!m_axis_aresetn) begin
      counter_r <= 0;
      m_axis_tvalid_r <= 0;
      m_axis_tlast_r <= 0;
      for (ii = 0; ii < 8; ii = ii + 1) begin
        m_axis_tdata_r[ii] <= ii;
      end
    end
    else begin
      m_axis_tvalid_r <= 1;

      if (m_axis_tvalid & m_axis_tready) begin
        for (ii = 0; ii < 8; ii = ii + 1) begin
          m_axis_tdata_r[ii] <= m_axis_tdata_r[ii] + 8;
        end

        if (counter_r == 127) begin
          m_axis_tlast_r <= 1;
        end
        else begin
          m_axis_tlast_r <= 0;
        end
      end

      counter_r <= counter_r + 1;
    end
  end
  
endmodule