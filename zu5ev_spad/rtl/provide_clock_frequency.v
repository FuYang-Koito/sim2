// As of IDE version 2024.1 and IP version 3.5, the EMAC TSU clock output from
// the Zynq block does not have a frequency associated with it.  It causes
// problems.  The number here should probably be changed when its output
// frequency is configured to something else.
module provide_clock_frequency
    ((* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clock_out CLK",
      X_INTERFACE_PARAMETER = "FREQ_HZ 249997498" *) output clock_out,
     input clock_in);
  assign clock_out = clock_in;
endmodule
