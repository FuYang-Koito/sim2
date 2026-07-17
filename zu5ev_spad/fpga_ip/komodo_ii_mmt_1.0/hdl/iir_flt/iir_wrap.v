module iir_flt
#(parameter DWIDTH = 32, CW = 25, CW_F = 23, GW_F = 23, FLT_CNT = 4, SFT = 8)
(
    input clk,
    input rst_n,
    input srst,

    input enb,

    input [FLT_CNT*CW*4-1:0] coeff,

    input signed [DWIDTH-1:0] data_i,
    input vld_i,

    output signed [DWIDTH-1:0] data_o
);
    localparam DWIDTH_INT = DWIDTH + SFT;
    
    wire [(FLT_CNT+1)*DWIDTH_INT-1:0] data_wire;
    wire signed [DWIDTH_INT-1:0] data_i_sft;
    wire [FLT_CNT:0] vld_wire;
    wire signed [DWIDTH_INT-1:0] data_o_sft;

    assign data_i_sft = data_i <<< SFT;
    assign data_wire[DWIDTH_INT-1:0] = $unsigned(data_i_sft);
    assign vld_wire[0] = vld_i;

    assign data_o_sft = $signed(data_wire[(FLT_CNT+1)*DWIDTH_INT-1 -: DWIDTH_INT]) >>> SFT;
    assign data_o = enb ? data_o_sft[DWIDTH-1:0] : data_i;

    genvar i;

    generate 
        for (i = 0; i < FLT_CNT; i = i + 1) begin: biquad_cascade
            biquad_flt #(
                .DWIDTH (DWIDTH_INT),
                .CW (CW),
                .CW_F (CW_F),
                .GW_F (GW_F)
            ) u_biquad_flt (
                .clk     (clk),
                .rst_n   (rst_n),
                .srst    (srst),

                .coeff_i ($signed(coeff[CW*4*(FLT_CNT-i)-1 -: CW*4])),

                .data_i  (data_wire[DWIDTH_INT*i +: DWIDTH_INT]),
                .vld_i   (vld_wire[i]),

                .data_o  (data_wire[DWIDTH_INT*(i+1) +: DWIDTH_INT]),
                .vld_o   (vld_wire[i+1])
            );
        end
    endgenerate

endmodule
