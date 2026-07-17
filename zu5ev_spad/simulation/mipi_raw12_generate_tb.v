`timescale 1ns / 1ps

module mipi_raw12_generate_tb
(
);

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

  reg data_trigger_r;

  wire m_axis_tvalid;
  wire [47:0] m_axis_tdata;
  wire [9:0] m_axis_tdest;
  wire m_axis_tlast;
  wire m_axis_tuser;

  genvar jj;

  wire [11:0] mipi_data_line [3:0];


generate
  for (jj = 0; jj < 4; jj = jj + 1) begin
    assign mipi_data_line[jj] = m_axis_tdata[jj * 12 +: 12];
  end
endgenerate


  always @(posedge clk) begin
    if (!rst_n) begin
      data_trigger_r <= 0;
    end
    else begin
      data_trigger_r <= ~data_trigger_r;
    end
  end

  mipi_raw12_generate #(
    .MAX_PIXEL_ID(4),
    .MAX_DATA_WORD_ID(15)
  ) uut_inst (
    .axis_aclk(clk),
    .axis_aresetn(rst_n),

    .data_trigger(data_trigger_r),

    .m_axis_tvalid(m_axis_tvalid),
    .m_axis_tready(1),
    .m_axis_tdata(m_axis_tdata),
    .m_axis_tdest(m_axis_tdest),
    .m_axis_tlast(m_axis_tlast),
    .m_axis_tuser(m_axis_tuser)
  );

endmodule
