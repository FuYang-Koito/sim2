
`timescale 1 ns / 1 ps


module encoder_genrate
#(
  parameter INCREMENT = 31
)
(
  input wire aclk,
  input wire aresetn,

  input wire trigger,

  output wire [31:0] encoder
);


  reg [31:0] encoder_r;

  assign encoder = encoder_r;

  always @(posedge aclk) begin
    if (!aresetn) begin
      encoder_r <= 0;
    end
    else begin
      if (trigger) begin
        encoder_r <= encoder_r + INCREMENT;
      end
    end
  end
  
endmodule
