module int_ctrl
(
    input clk,
    input rst_n,
    input srst,

    input rd_en,
    input int_en,
    input [7:0] addr,

    input vld_50Hz,
    output reg vld_50Hz_int
);

    wire int_clear;
    assign int_clear = addr[7] & rd_en;

    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            vld_50Hz_int <= 1'b0;
        else if (srst)
            vld_50Hz_int <= 1'b0;
        else if (vld_50Hz && int_en)
            vld_50Hz_int <= 1'b1;
        else if (int_clear)
            vld_50Hz_int <= 1'b0;
        else
            vld_50Hz_int <= vld_50Hz_int;

endmodule
