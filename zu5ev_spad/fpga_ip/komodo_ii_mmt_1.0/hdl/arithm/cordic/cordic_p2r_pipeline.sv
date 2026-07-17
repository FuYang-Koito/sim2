`timescale 1 ns / 1 ps

`include "functions/cordic_param.vh"

module cordic_p2r_pipeline
#(
    parameter DWIDTH = 16,
    parameter STG = 15,
    parameter PHASE_W = 20
)
(
    input logic clk,
    input logic rst_n,
    input logic srst,

    input logic signed [DWIDTH-1:0] x_re_i,
    input logic signed [DWIDTH-1:0] x_im_i,
    input logic x_vld_i,

    input logic [PHASE_W-1:0] phase_i,

    output logic signed [DWIDTH-1:0] x_re_o,
    output logic signed [DWIDTH-1:0] x_im_o,
    output logic x_vld_o
);

    typedef enum logic
    {
        IDLE = 1'b0,
        PIPE = 1'b1
    } state_e;

    state_e curr_state, next_state;

    /***Quadrant Conversion***/
    logic signed [DWIDTH-1:0] x_re_first_qd, x_im_first_qd;

    quad_conv #(
        .DWIDTH (DWIDTH)
    ) u_quad_conv (
        .quadrant (phase_i[PHASE_W-1 -: 2]),

        .x_re_i   (x_re_i),
        .x_im_i   (x_im_i),
        
        .x_re_o   (x_re_first_qd),
        .x_im_o   (x_im_first_qd)
    );

    localparam [DWIDTH-1:0] UPLMT = {1'b0,{DWIDTH-1{1'b1}}};
    localparam [DWIDTH-1:0] LWLMT = {1'b1,{DWIDTH-1{1'b0}}};
    localparam STG_W = $clog2(STG);

    logic [STG_W-1:0] stg_cnt_nxt, stg_cnt;
    logic signed [DWIDTH+2-1:0] re_pipe_nxt, re_pipe_reg, re_pipe_o;
    logic signed [DWIDTH+2-1:0] im_pipe_nxt, im_pipe_reg, im_pipe_o;
    logic signed [PHASE_W-2:0] phase_pipe_nxt, phase_pipe_reg, phase_pipe_o;

    logic signed [DWIDTH+2+16-1:0] x_re_comp, x_im_comp;

    logic signed [DWIDTH-1:0] x_re_nxt, x_im_nxt;
    logic signed [DWIDTH-1:0] x_re_sat, x_im_sat;
    logic x_vld_nxt;

    logic cal_done;

    assign cal_done = (curr_state == PIPE) && (stg_cnt == STG_W'(STG) - 1'b1);

    assign x_re_comp = (re_pipe_o * K15) >>> 16;
    assign x_im_comp = (im_pipe_o * K15) >>> 16;

    assign x_re_sat = (x_re_comp[DWIDTH-1+:3] == 3'b001) ? UPLMT :
                      (x_re_comp[DWIDTH-1+:3] == 3'b110) ? LWLMT : DWIDTH'(x_re_comp);
    
    assign x_im_sat = (x_im_comp[DWIDTH-1+:3] == 3'b001) ? UPLMT :
                      (x_im_comp[DWIDTH-1+:3] == 3'b110) ? LWLMT : DWIDTH'(x_im_comp);

    cordic_rotate_comb #(
        .DWIDTH  (DWIDTH+2),
        .PHASE_W (PHASE_W-1)
    ) u_cordic_rotate_comb (
        .phase_i (phase_pipe_reg),
        .iter    (stg_cnt),
        .d_re_i  (re_pipe_reg),
        .d_im_i  (im_pipe_reg),
        .d_re_o  (re_pipe_o),
        .d_im_o  (im_pipe_o),
        .phase_o (phase_pipe_o)
    );

    always_ff @(posedge clk, negedge rst_n) 
        if (!rst_n)
            curr_state <= IDLE;
        else if (srst)
            curr_state <= IDLE;
        else 
            curr_state <= next_state;

    always_comb begin
        next_state = IDLE;
        case (curr_state)
            IDLE:
                next_state = x_vld_i ? PIPE : IDLE;
            PIPE:
                next_state = cal_done ? IDLE : PIPE;
            default:
                next_state = IDLE;
        endcase
    end

    always_comb begin
        stg_cnt_nxt = '0;
        re_pipe_nxt = '0;
        im_pipe_nxt = '0;
        phase_pipe_nxt = '0;
        x_re_nxt = x_re_o;
        x_im_nxt = x_im_o;
        x_vld_nxt = '0;
        case (curr_state)
            IDLE:
                if (next_state == PIPE) begin
                    re_pipe_nxt = (DWIDTH+2)'(x_re_first_qd);
                    im_pipe_nxt = (DWIDTH+2)'(x_im_first_qd);
                    phase_pipe_nxt = {1'b0,phase_i[0 +: PHASE_W-2]};
                end
            PIPE:
                if (next_state == PIPE) begin
                    stg_cnt_nxt = stg_cnt + 1'b1;
                    re_pipe_nxt = re_pipe_o;
                    im_pipe_nxt = im_pipe_o;
                    phase_pipe_nxt = phase_pipe_o;
                end
                else begin
                    x_re_nxt = x_re_sat;
                    x_im_nxt = x_im_sat;
                    x_vld_nxt = 1'b1;
                end
            default: begin
                stg_cnt_nxt = '0;
                re_pipe_nxt = '0;
                im_pipe_nxt = '0;
                phase_pipe_nxt = '0;
                x_re_nxt = '0;
                x_im_nxt = '0;
                x_vld_nxt = '0;
            end
        endcase
    end

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            stg_cnt <= '0;
            re_pipe_reg <= '0;
            im_pipe_reg <= '0;
            phase_pipe_reg <= '0;
            x_re_o <= '0;
            x_im_o <= '0;
            x_vld_o <= '0;
        end
        else if (srst) begin
            stg_cnt <= '0;
            re_pipe_reg <= '0;
            im_pipe_reg <= '0;
            phase_pipe_reg <= '0;
            x_re_o <= '0;
            x_im_o <= '0;
            x_vld_o <= '0;
        end
        else begin
            stg_cnt <= stg_cnt_nxt;
            re_pipe_reg <= re_pipe_nxt;
            im_pipe_reg <= im_pipe_nxt;
            phase_pipe_reg <= phase_pipe_nxt;
            x_re_o <= x_re_nxt;
            x_im_o <= x_im_nxt;
            x_vld_o <= x_vld_nxt;
        end
    end

endmodule
