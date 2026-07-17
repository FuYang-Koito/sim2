`timescale 1 ns / 1 ps

`include "functions/cordic_param.vh"

module phase_angle
#(parameter DWIDTH = 16, STG = 15, PHASE_W = 20)
(
    input clk,
    input rst_n,
    input srst,

    input [DWIDTH-1:0] x_re_i,
    input [DWIDTH-1:0] x_im_i,
    input x_vld_i,

    output reg signed [PHASE_W-1:0] phase_o,
    output reg signed [DWIDTH-1:0] mag_o,
    output reg phase_vld_o
);

    wire signed [DWIDTH-1:0] x_re_abs;

    assign x_re_abs = x_re_i[DWIDTH-1] ? -x_re_i : x_re_i;

    /***Phase Extraction Pipeline***/
    wire signed [DWIDTH+2-1:0] d_re_pipe [0:STG];
    wire signed [DWIDTH+2-1:0] d_im_pipe [0:STG];
    wire [STG:0] d_vld_pipe;
    wire [STG:0] x_re_sign_pipe;

    wire signed [PHASE_W-1:0] phase_pipe [0:STG];

    wire signed [PHASE_W-1:0] phase_o_nxt;

    assign phase_pipe[0] = {PHASE_W{1'b0}};
    assign d_re_pipe[0] = {2'b0,x_re_abs};
    assign d_im_pipe[0] = {{2{x_im_i[DWIDTH-1]}},x_im_i};
    assign d_vld_pipe[0] = x_vld_i;
    assign x_re_sign_pipe[0] = x_re_i[DWIDTH-1];

    genvar i;

    generate
        for(i = 0;i < STG; i = i + 1) begin: phase_angle_pipe
            phase_angle_iter #(
                .DWIDTH      (DWIDTH+2),
                .PHASE_W (PHASE_W)
            ) u_phase_angle_iter (
                .clk     (clk),
                .rst_n   (rst_n),
                .srst    (srst),

                .phase_i (phase_pipe[i]),

                .iter    (i[4:0]),

                .d_re_i  (d_re_pipe[i]),
                .d_im_i  (d_im_pipe[i]),
                .d_vld_i (d_vld_pipe[i]),

                .x_re_sign_i (x_re_sign_pipe[i]),

                .d_re_o  (d_re_pipe[i+1]),
                .d_im_o  (d_im_pipe[i+1]),
                .d_vld_o (d_vld_pipe[i+1]),

                .x_re_sign_o (x_re_sign_pipe[i+1]),

                .phase_o (phase_pipe[i+1])
            );
        end
    endgenerate

    assign phase_o_nxt = x_re_sign_pipe[STG] ? (PI - phase_pipe[STG]) : phase_pipe[STG];

    wire [DWIDTH+2+16-1:0] mag;
    wire [DWIDTH-1:0] mag_nxt;  //Overflow compensation

    assign mag = (d_re_pipe[STG] * K15) >>> 16;
    assign mag_nxt = (mag[DWIDTH-1+:3] == 3'b001) ? 16'h7fff :
                     (mag[DWIDTH-1+:3] == 3'b110) ? 16'h8000 : mag[DWIDTH-1:0];
    
    /***Phase value output***/
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phase_o <= {PHASE_W{1'b0}};
            mag_o <= {DWIDTH{1'b0}};
            phase_vld_o <= 1'b0;
        end
        else if (srst) begin
            phase_o <= {PHASE_W{1'b0}};
            mag_o <= {DWIDTH{1'b0}};
            phase_vld_o <= 1'b0;
        end
        else if (d_vld_pipe[STG]) begin
            phase_o <= phase_o_nxt;
            mag_o <= mag_nxt[DWIDTH-1:0];
            phase_vld_o <= 1'b1;
        end
        else
            phase_vld_o <= 1'b0;
    end

endmodule
