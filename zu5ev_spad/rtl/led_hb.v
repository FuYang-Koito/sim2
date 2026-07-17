`timescale 1ns / 1ps

module led_hb #(parameter WIDTH = 26)
(
  input wire clk,
  input wire rst_n,

  output wire led_hb
);

  reg [WIDTH-1:0] hb_cnt;

  assign led_hb = hb_cnt[WIDTH-1];

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) hb_cnt <= {WIDTH{1'b0}};
    else      hb_cnt <= hb_cnt + 1'b1;
  end

endmodule
