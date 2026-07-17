`timescale 1 ns / 1 ps

`include "cordic_param.vh"

module cordic_rotate_iter
#(parameter DW = 18, PHASE_W = 20)
(
    input clk,
    input rst_n,
    input srst,

    input signed [PHASE_W-1:0] phase_i,

    input [4:0] iter,

    input signed [DW-1:0] d_re_i,
    input signed [DW-1:0] d_im_i,
    input d_vld_i,

    output reg signed [DW-1:0] d_re_o,
    output reg signed [DW-1:0] d_im_o,
    output reg d_vld_o,

    output reg signed [PHASE_W-1:0] phase_o
);

    reg [DW-1:0] d_re_nxt, d_im_nxt;
    reg [PHASE_W-1:0] phase_nxt;

    always @* begin
        if (phase_i[PHASE_W-1]) begin
            d_re_nxt = d_re_i + (d_im_i >>> iter);
            d_im_nxt = d_im_i - (d_re_i >>> iter);
            phase_nxt = phase_i + ARCTAN[(iter*18) +: 18];
        end
        else begin
            d_re_nxt = d_re_i - (d_im_i >>> iter);
            d_im_nxt = d_im_i + (d_re_i >>> iter);
            phase_nxt = phase_i - ARCTAN[(iter*18) +: 18];
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            d_re_o <= {DW{1'b0}};
            d_im_o <= {DW{1'b0}};
            phase_o <= {PHASE_W{1'b0}};
            d_vld_o <= 1'b0;
        end
        else if (srst) begin
            d_re_o <= {DW{1'b0}};
            d_im_o <= {DW{1'b0}};
            phase_o <= {PHASE_W{1'b0}};
            d_vld_o <= 1'b0;
        end
        else if (d_vld_i) begin
            d_re_o <= d_re_nxt;
            d_im_o <= d_im_nxt;
            phase_o <= phase_nxt;
            d_vld_o <= 1'b1;
        end
        else begin
            d_re_o <= d_re_o;
            d_im_o <= d_im_o;
            d_vld_o <= 1'b0;
        end
    end

endmodule
