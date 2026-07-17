// Signed Multiplier

module multiplier #(
    parameter A_WIDTH = 32,
    parameter B_WIDTH = 16,
    parameter OUT_WIDTH = 64
)
(
    input  [A_WIDTH-1:0] a,
    input  [B_WIDTH-1:0] b,
    output [OUT_WIDTH-1:0] dout
);
    wire signed [OUT_WIDTH-1:0] mul;

    assign mul = OUT_WIDTH'($signed(a) * $signed(b));
    assign dout = $unsigned(mul);
/*
    wire [A_WIDTH-1:0] a_abs;
    wire [B_WIDTH-1:0] b_abs;
    wire out_sign;
    wire [OUT_WIDTH-1:0] mul;

    assign a_abs = a[A_WIDTH-1]? (~a + 1'b1) : a;
    assign b_abs = b[B_WIDTH-1]? (~b + 1'b1) : b;
    assign out_sign = a[A_WIDTH-1] ^ b[B_WIDTH-1];

    assign mul = a_abs[7:0] * b_abs + {(a_abs[15:8] * b_abs), 8'b0} + {(a_abs[23:16] * b_abs), 16'b0}  + {(a_abs[31:24] * b_abs), 24'b0};
    assign dout = out_sign? (~mul + 1'b1) : mul;
*/   

endmodule
