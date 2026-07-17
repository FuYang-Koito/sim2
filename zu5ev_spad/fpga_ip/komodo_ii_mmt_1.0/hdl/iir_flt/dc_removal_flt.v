module dc_removal_flt
#(parameter DWIDTH = 32, CW = 25, CW_F = 23, GW_F = 23, FLT_CNT = 2)
(
    input clk,
    input rst_n,
    input srst,

    input enb,
    
    input [FLT_CNT*CW*4-1:0] coeff,

    input signed [DWIDTH-8-1:0] data_i,

    input vld_1KHz,

    output reg signed [DWIDTH-8-1:0] data_o
);

    wire signed [DWIDTH-1:0] data_wire [0:FLT_CNT];
    wire [FLT_CNT:0] vld_wire;

    wire signed [DWIDTH-1:0] iir_data_o = data_wire[FLT_CNT] >>> 6;

    wire signed [DWIDTH-8-1:0] data_nxt;

    assign vld_wire[0] = vld_1KHz;

    assign data_wire[0] = data_i <<< 6;
    assign data_nxt = enb ? (data_i - iir_data_o[15:0]) : data_i;

    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            data_o <= $signed({(DWIDTH-8){1'b0}});
        else if (srst)
            data_o <= $signed({(DWIDTH-8){1'b0}});
        else
            data_o <= data_nxt;

    genvar i;

    generate 
        for (i = 0; i < FLT_CNT; i = i + 1) begin: biquad_cascade
            biquad_flt #(
                .DWIDTH (DWIDTH),
                .CW (CW),
                .CW_F (CW_F),
                .GW_F (GW_F)
            ) u_biquad_flt (
                .clk     (clk),
                .rst_n   (rst_n),
                .srst    (srst),

                .coeff_i ($signed(coeff[CW*4*(FLT_CNT-i)-1 -: (CW*4)])),

                .data_i  (data_wire[i]),
                .vld_i   (vld_wire[i]),

                .data_o  (data_wire[i+1]),
                .vld_o   (vld_wire[i+1])
            );
        end
    endgenerate

endmodule
