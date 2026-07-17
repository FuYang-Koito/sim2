`timescale 1ns / 1ps

module test_csi_ambient_data_formatter
(
);

  // generate clock
  reg clk, rst_n;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  initial begin
    rst_n = 0;
    #100;
    rst_n = 1;
  end

  reg m_axis_tready_r;
  wire m_axis_tlast;
  wire [31:0] m_axis_pixel_0, m_axis_pixel_1;
  wire m_axis_tvalid;

  reg s_axis_tvalid_r;
  reg [23:0] pixel_0_r, pixel_1_r;
  wire s_axis_tready;
  reg s_axis_tlast_r;
  reg s_axis_tuser_r;


  always @(posedge clk) begin
    if (!rst_n) begin
      m_axis_tready_r <= 0;
      s_axis_tvalid_r <= 0;
      pixel_0_r <= 0;
      pixel_1_r <= 1;
      s_axis_tlast_r <= 0;
      s_axis_tuser_r <= 0;
    end
    else begin
      s_axis_tvalid_r <= 1;
      if (s_axis_tvalid_r & s_axis_tready) begin
        pixel_0_r <= pixel_0_r + 1;
        pixel_1_r <= pixel_1_r + 1;
        s_axis_tlast_r <= ~s_axis_tlast_r;
        s_axis_tuser_r <= ~s_axis_tuser_r;
      end

      m_axis_tready_r <= 1;
    end
  end
  
  csi_ambient_data_formatter uut (
    .axis_aclk(clk),
    .axis_aresetn(rst_n),

    .s_axis_tvalid(s_axis_tvalid_r),
    .s_axis_tready(s_axis_tready),
    .s_axis_tdata({pixel_1_r, pixel_0_r}),
    .s_axis_tuser(s_axis_tuser_r),
    .s_axis_tlast(s_axis_tuser_r),

    .m_axis_tvalid(m_axis_tvalid),
    .m_axis_tready(m_axis_tready_r),
    .m_axis_tdata({m_axis_pixel_1, m_axis_pixel_0}),
    .m_axis_tlast(m_axis_tlast)
  );
endmodule