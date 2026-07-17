// Max / Min comparator

module max_min #(
    parameter DATA_WIDTH = 32
)
(
    input  sel, // 1'b0 - MIN; 1'b1 - MAX
    input  [DATA_WIDTH-1:0] a,
    input  [DATA_WIDTH-1:0] b,
    output [DATA_WIDTH-1:0] dout
);
    reg [DATA_WIDTH-1:0] max;
    reg [DATA_WIDTH-1:0] min;

    assign dout = sel? max: min;
    always @ (*) begin
        if ($signed(a) >= $signed(b)) begin
            max = a;
            min = b;
        end
        else begin
            max = b;
            min = a;
        end
    end

endmodule
