module test_csi_trigger_emulator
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

  reg trigger_signal;

  always begin
    trigger_signal = 1; #2000;
    trigger_signal = 0; #2000;
  end

  wire f_sync, s_sync;
  wire trg_i;
  wire pst_trg;

  cis_trigger_emulator #(
  ) uut (
    .aclk(clk),
    .aresetn(rst_n),

    .ext_trigger(trigger_signal),
    .f_sync(f_sync),
    .s_sync(s_sync),
    .trg_i(trg_i),
    .pst_trg(pst_trg)
  );
  
endmodule