`timescale 1ns / 1ps

module test_dac_square_wave_generate
(
);

  // generate clock
  reg clk, rst_n;

  reg testbench_rst_n;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  initial begin
    rst_n = 0;
    testbench_rst_n = 0;
    #100;
    rst_n = 1;
    #100;
    testbench_rst_n = 1;
  end

  wire dac_out_valid;
  wire [11:0] dac_out;


  dac_square_wave_generate uut (
    .aclk(clk),
    .aresetn(rst_n),
    .enable(1),

    .dac_control(12'd200),

    .half_period_prescaler(32'd99009),
    .dac_out_prescaler(32'd6250),

    .dac_out(dac_out),
    .dac_valid(dac_out_valid)
  );

endmodule