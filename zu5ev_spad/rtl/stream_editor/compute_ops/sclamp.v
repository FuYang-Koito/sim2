// Signed Clamp
// out = (in < min)? min : (in > max)? max : in;

module sclamp #(
    parameter DATA_WIDTH = 32
)
(
    input  [DATA_WIDTH-1:0] din,
    input  [DATA_WIDTH-1:0] min,
    input  [DATA_WIDTH-1:0] max,
    output [DATA_WIDTH-1:0] dout
);
    reg signed [DATA_WIDTH-1:0] signed_out;

    assign dout = $unsigned(signed_out);

    always @(*) begin
        if ($signed(min) > $signed(max))
            signed_out = $signed(din);
        else if ($signed(din) < $signed(min))
            signed_out = $signed(min);
        else if ($signed(din) > $signed(max))
            signed_out = $signed(max);
        else
            signed_out = $signed(din);
    end


endmodule
