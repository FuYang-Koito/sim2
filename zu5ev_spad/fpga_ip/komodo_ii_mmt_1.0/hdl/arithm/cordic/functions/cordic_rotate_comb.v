`timescale 1 ns / 1 ps

`include "cordic_param.vh"

module cordic_rotate_comb
#(parameter DWIDTH = 18, STG = 15, PHASE_W = 20)
(
    input signed [PHASE_W-1:0] phase_i,
    input [$clog2(STG)-1:0] iter,

    input signed [DWIDTH-1:0] d_re_i,
    input signed [DWIDTH-1:0] d_im_i,

    output reg signed [DWIDTH-1:0] d_re_o,
    output reg signed [DWIDTH-1:0] d_im_o,

    output reg signed [PHASE_W-1:0] phase_o
);

    always @* begin
        if (phase_i[PHASE_W-1]) begin
            d_re_o = d_re_i + (d_im_i >>> iter);
            d_im_o = d_im_i - (d_re_i >>> iter);
            phase_o = phase_i + ARCTAN[(iter*18) +: 18];
        end
        else begin
            d_re_o = d_re_i - (d_im_i >>> iter);
            d_im_o = d_im_i + (d_re_i >>> iter);
            phase_o = phase_i - ARCTAN[(iter*18) +: 18];
        end
    end

endmodule
