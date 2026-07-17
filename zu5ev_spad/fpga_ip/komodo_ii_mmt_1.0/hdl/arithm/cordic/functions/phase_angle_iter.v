`timescale 1 ns / 1 ps

`include "cordic_param.vh"

module phase_angle_iter
#(parameter DWIDTH = 18, PHASE_W = 20)
(
    input clk,
    input rst_n,
    input srst,

    input signed [PHASE_W-1:0] phase_i,

    input [4:0] iter,

    input signed [DWIDTH-1:0] d_re_i,
    input signed [DWIDTH-1:0] d_im_i,
    input d_vld_i,

    input x_re_sign_i,

    output reg signed [DWIDTH-1:0] d_re_o,
    output reg signed [DWIDTH-1:0] d_im_o,
    output reg d_vld_o,

    output reg x_re_sign_o,

    output reg signed [PHASE_W-1:0] phase_o
);

    reg signed [DWIDTH-1:0] d_re_nxt, d_im_nxt;
    reg signed [PHASE_W-1:0] phase_nxt;

    always @* begin
        if (d_im_i[DWIDTH-1]) begin
            d_re_nxt = d_re_i - (d_im_i >>> iter);
            d_im_nxt = d_im_i + (d_re_i >>> iter);
            phase_nxt = phase_i - ARCTAN[(iter*18) +: 18];
        end
        else begin
            d_re_nxt = d_re_i + (d_im_i >>> iter);
            d_im_nxt = d_im_i - (d_re_i >>> iter);
            phase_nxt = phase_i + ARCTAN[(iter*18) +: 18];
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            d_re_o <= {DWIDTH{1'b0}};
            d_im_o <= {DWIDTH{1'b0}};
            phase_o <= {PHASE_W{1'b0}};
            d_vld_o <= 1'b0;
            x_re_sign_o <= 1'b0;
        end
        else if (srst) begin
            d_re_o <= {DWIDTH{1'b0}};
            d_im_o <= {DWIDTH{1'b0}};
            phase_o <= {PHASE_W{1'b0}};
            d_vld_o <= 1'b0;
            x_re_sign_o <= 1'b0;
        end
        else if (d_vld_i) begin
            d_re_o <= d_re_nxt;
            d_im_o <= d_im_nxt;
            phase_o <= phase_nxt;
            d_vld_o <= 1'b1;
            x_re_sign_o <= x_re_sign_i;
        end
        else begin
            d_re_o <= d_re_o;
            d_im_o <= d_im_o;
            phase_o <= phase_o;
            d_vld_o <= 1'b0;
            x_re_sign_o <= x_re_sign_o;
        end
    end

endmodule
