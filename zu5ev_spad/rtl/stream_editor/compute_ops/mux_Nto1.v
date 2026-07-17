module mux_Nto1 #(
    parameter DIN_WIDTH = 64,
    parameter SEL_WIDTH = 6
)
(
    input [DIN_WIDTH-1:0] din,
    input [SEL_WIDTH-1:0] sel,
    output                dout
);
    assign dout = din[sel];

endmodule
