// Signed Adder(Subtractor) with specified bitwidth
// Overflow strategy: saturate = 1'b0 - wrap-around; saturate = 1'b1 - saturated

module adder #(
    parameter IN_WIDTH = 64,
    parameter OUT_WIDTH = 64
)
(
    input  saturate,
    input  sub,
    input  [IN_WIDTH-1:0] a,
    input  [IN_WIDTH-1:0] b,
    output [OUT_WIDTH-1:0] dout
);

    wire signed [IN_WIDTH:0] sum;
    wire        [IN_WIDTH:0] sum_uns;

    wire overflow;
    wire out_sign;

    assign sum = sub? ($signed(a) - $signed(b)) : ($signed(a) + $signed(b));
    assign sum_uns = $unsigned(sum);
    assign out_sign = sum_uns[IN_WIDTH];

    generate
        if (OUT_WIDTH > IN_WIDTH) begin: case_no_ov
            assign dout = {{(OUT_WIDTH-IN_WIDTH-1){out_sign}}, sum_uns}; // sign extension
        end
        else begin: case_ov
            assign overflow = |(sum_uns[IN_WIDTH:OUT_WIDTH-1]^{(IN_WIDTH-OUT_WIDTH+2){out_sign}});
            assign dout = (saturate && overflow)? {out_sign, {(OUT_WIDTH-1){~out_sign}}} : sum_uns[OUT_WIDTH-1:0];
        end
    endgenerate

endmodule
