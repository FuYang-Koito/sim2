// Sign Extension

module sign_ext #(
    parameter DATA_WIDTH = 32,
    parameter OP_WIDTH = 8
)
(
    input  sign, // 1'b1 - actuall sign extension; 1'b0 - 0 padding
    input  [OP_WIDTH-1:0]   valid_width,
    input  [DATA_WIDTH-1:0] din,
    output reg [DATA_WIDTH-1:0] dout
);
//    parameter VALID_SHIFT_WIDTH = $clog2(DATA_WIDTH);

    wire din_sign;
    wire [DATA_WIDTH-1:0] ext_0_mask;
    wire [DATA_WIDTH-1:0] ext_1_mask;

    assign din_sign = |((1'b1 << (valid_width - 1'b1)) & din);
    assign ext_1_mask = {DATA_WIDTH{1'b1}} << valid_width;
    assign ext_0_mask = ~ext_1_mask;

    always @ (*) begin
        if ((valid_width == 0) || (valid_width > DATA_WIDTH))
            dout = din;
        else
            if (sign && din_sign)
                dout = ext_1_mask | din;
            else
                dout = ext_0_mask & din;
    end

endmodule
