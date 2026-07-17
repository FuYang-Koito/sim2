// The DAC loadn pulse needs to be at least 15 ns wide.  The generate pulse is
// internally 5 ns wide.  It is extended to 7 clock cycles so it is wide enough.
module drive_dac_loadn
    (input wire clk,
     input wire rst_n,
     input wire timer_pulse,
     output reg dac_loadn);
  reg [2 : 0] count;

  // Even though the code is written with rst_n being the reset signal, the
  // compiled design may use it like another combinational signal.  Then the
  // initial value of dac_loadn may be 0.  When this happens, the pin goes low
  // for about 20 μs when the device powers up.  It causes the DAC to output 0
  // V.  It produces noise.
  initial
    dac_loadn <= 1'b1;

  always @(posedge clk)
    if (!rst_n) begin
      count <= 0;
      dac_loadn <= 1'b1;
    end else begin
      if (timer_pulse)
        count <= 7;
      else if (count != 0)
        count <= count - 1;
      dac_loadn <= count == 0;
    end
endmodule
