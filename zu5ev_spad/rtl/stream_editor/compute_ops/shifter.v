// shifter

module shifter #(
    parameter DATA_WIDTH = 64,
    parameter SHIFT_WIDTH = 6
)
(
    input  direction,  // 1'b0 - right shift; 1'b1 - left shift
    input  arithmetic, // 1'b0 - logical; 1'b1 - arithmetic
    input  [SHIFT_WIDTH-1:0] value,
    input  [DATA_WIDTH-1:0] din,
    output [DATA_WIDTH-1:0] dout
);

    assign dout = direction? (din << value) : arithmetic? $unsigned($signed(din) >>> value) : (din >> value);

endmodule
