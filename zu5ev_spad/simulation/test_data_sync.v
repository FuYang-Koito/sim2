`timescale 1ns / 1ps

module test_data_sync
(
);
  
  // generate clock
  reg clk, rst_n;
  reg clk_slow;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  always begin
    clk_slow = 1; #5;
    clk_slow = 0; #5;
  end

  initial begin
    rst_n = 0;
    #100;
    rst_n = 1;
  end


  reg d;

  always @(posedge clk_slow) begin
    if (!rst_n) begin
      d <= 0;
    end
    else begin
      d <= d + 1;
    end
  end

  data_sync #(
    .TDATA_WIDTH(1)
  ) uut (
    .aclk(clk),
    .aresetn(rst_n),

    .d(d),
    .q(q)
  );

endmodule
