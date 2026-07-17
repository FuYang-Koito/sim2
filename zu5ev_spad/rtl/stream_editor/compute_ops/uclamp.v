// Unsigned Clamp
// out = (in < min)? min : (in > max)? max : in;

module uclamp #(
    parameter DATA_WIDTH = 32
)
(
    input  [DATA_WIDTH-1:0] din,
    input  [DATA_WIDTH-1:0] min,
    input  [DATA_WIDTH-1:0] max,
    output reg [DATA_WIDTH-1:0] dout
);

    always @(*) begin
        if (min > max)
            dout = din;
        else if (din < min)
            dout = min;
        else if (din > max)
            dout = max;
        else
            dout = din;
    end


endmodule
