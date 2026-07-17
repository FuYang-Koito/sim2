module rstn_sync (clk, arst, srst);
  input		clk, arst;
  output reg	srst;

  reg p;
  
  always @(negedge arst or posedge clk)
      if (!arst)  p <= 1'b0;
      else        p <= 1'b1;
  
  always @(negedge arst or posedge clk)
      if (!arst)  srst <= 1'b0;
      else        srst <= p;

endmodule
