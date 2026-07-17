`timescale 1 ns / 1 ps

module top_max_values #(
  parameter WIDTH=12
) (
  input  wire clk,
  input  wire reset_n,
  input  wire [WIDTH-1:0] value,
  input  wire             valid,
  output wire [WIDTH-1:0] top1,
  output wire [WIDTH-1:0] top2,
  output wire [WIDTH-1:0] top3
);

  reg [WIDTH-1:0] max1, max2, max3;

  always @(posedge clk) begin
    if (!reset_n) begin
      max1 <= 0;
      max2 <= 0;
      max3 <= 0;
    end else begin
      if (valid)
        begin
          if (value > max1) begin
            max3 <= max2;
            max2 <= max1;
            max1 <= value;
          end else if (value > max2) begin
            max3 <= max2;
            max2 <= value;
          end else if (value > max3) begin
            max3 <= value;
          end
        end
    end
  end

  assign top1 = max1;
  assign top2 = max2;
  assign top3 = max3;

endmodule