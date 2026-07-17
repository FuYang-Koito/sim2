`timescale 1ns / 1ps

module test_axis_merge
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



  reg s00_axis_tvalid;
  wire s00_axis_tready;
  reg [31:0] s00_axis_tdata;
  reg s00_axis_tlast;

  
  reg s01_axis_tvalid;
  wire s01_axis_tready;
  reg [31:0] s01_axis_tdata;
  reg s01_axis_tlast;

  wire m_axis_tvalid;
  wire [31:0] m_axis_tdata;
  wire m_axis_tlast;
  wire m_axis_tid;



  always @(posedge clk) begin
    if (!rst_n) begin
      s00_axis_tvalid <= 0;
      s00_axis_tdata <= 0;
      s00_axis_tlast <= 0;
    end
    else begin
      s00_axis_tvalid <= 1;

      if (s00_axis_tvalid & s00_axis_tready) begin
        if (s00_axis_tdata == 3) begin
          s00_axis_tlast <= 1;
          s00_axis_tdata <= 0;
        end
        else begin
          s00_axis_tlast <= 0;
          s00_axis_tdata <= s00_axis_tdata + 1;
        end
      end
    end
  end


  always @(posedge clk) begin
    if (!rst_n) begin
      s01_axis_tvalid <= 0;
      s01_axis_tdata <= 9;
      s01_axis_tlast <= 0;
    end
    else begin
      s01_axis_tvalid <= 1;

      if (s01_axis_tvalid & s01_axis_tready) begin
        if (s01_axis_tdata == 13) begin
          s01_axis_tlast <= 1;
          s01_axis_tdata <= 9;
        end
        else begin
          s01_axis_tlast <= 0;
          s01_axis_tdata <= s01_axis_tdata + 1;
        end
      end
    end
  end

  axis_merge axis_merge_inst (
    .aclk(clk),
    .aresetn(rst_n),

    .s00_axis_tvalid(s00_axis_tvalid),
    .s00_axis_tready(s00_axis_tready),
    .s00_axis_tdata(s00_axis_tdata),
    .s00_axis_tlast(s00_axis_tlast),

    .s01_axis_tvalid(s01_axis_tvalid),
    .s01_axis_tready(s01_axis_tready),
    .s01_axis_tdata(s01_axis_tdata),
    .s01_axis_tlast(s01_axis_tlast),

    .m_axis_tvalid(m_axis_tvalid),
    .m_axis_tready(1),
    .m_axis_tdata(m_axis_tdata),
    .m_axis_tlast(m_axis_tlast),
    .m_axis_tid(m_axis_tid)
  );

endmodule
