/***************************************************************************
Project   : NEU_CHIP
Module    : clk_sync
Author    : CA
Date      : 2014-12-23
***************************************************************************/
module clk_sync (clk, d, q);

  input clk;
  input d;
  output q;

  reg s1,s2; 
  
  always @(posedge clk)
      s1 <= d;

  always @(posedge clk)
      s2 <= s1;
  	
  assign q = s2;

endmodule
