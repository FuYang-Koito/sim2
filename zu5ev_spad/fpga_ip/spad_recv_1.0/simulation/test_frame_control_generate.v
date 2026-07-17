
`timescale 1 ns / 1 ps

module test_frame_control_generate
(
);

  // generate clock
  reg clk, rst_n;

  reg external_trigger;

  reg testbench_rst_n;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  always begin
    external_trigger = 1; #100;
    external_trigger = 0; #100;
  end

  initial begin
    rst_n = 0;
    testbench_rst_n = 0;
    #100;
    rst_n = 1;
    #100;
    testbench_rst_n = 1;
  end

  wire f_sync;
  wire s_sync;
  wire trg_i;
  wire pst_trg;


  frame_control_generate #(
  ) uut (
    .aclk(clk),
    .aresetn(rst_n),
    .external_trigger(external_trigger),

    .nr_slot(3),
    .nr_trigger(3),
    .trigger_interval(500),
    .slot_interval(16000),

    .f_sync(f_sync),
    .s_sync(s_sync),
    .trg_i(trg_i),
    .pst_trg(pst_trg)
  );
  
endmodule