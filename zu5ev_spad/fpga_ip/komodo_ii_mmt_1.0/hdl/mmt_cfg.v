`timescale 1 ns / 1 ps

module mmt_cfg
(
    input clk,
    input rst_n,

    input wire [32*32-1:0] configs,

//
    output wire x_axis_en,
    output wire z_axis_en,
    output wire [1:0] smpl_rate_sel,
    output wire x_unwrapper_invert,
    output wire z_unwrapper_invert,
    output wire [7:0] x_enc_input_width,
    output wire [7:0] z_enc_input_width,
    output wire nova_mode,
    output wire [1:0] fr_rst_delay,
    output wire interrupt_en,
/*0*/
    output wire [14:0] x_target_gain,
    output wire [7:0] x_base_freq,
/*1*/
    output wire [14:0] z_target_gain,
    output wire [7:0] z_base_freq,
/*2*/
    output wire [15:0] x_kp_cfg_freq,
    output wire [17:0] x_ki_cfg_freq,
/*3*/
    output wire [7:0] x_max_freq,
/*4*/
    output wire [15:0] z_kp_cfg_freq,
    output wire [17:0] z_ki_cfg_freq,
/*5*/
    output wire [7:0] z_max_freq,
/*6*/

    output wire [15:0] x_kp_cfg_gain,
    output wire [17:0] x_ki_cfg_gain,
    output wire [17:0] x_kb_cfg_gain,
/*7*/
    output wire [15:0] x_max_gain,
    output wire [15:0] x_min_gain,
/*8*/

    output wire [15:0] z_kp_cfg_gain,
    output wire [17:0] z_ki_cfg_gain,
    output wire [17:0] z_kb_cfg_gain,
/*9*/
    output wire [15:0] z_max_gain,
    output wire [15:0] z_min_gain,
/*10*/

    output wire [19:0] x_phase_shift,
/*11*/
    output wire [19:0] z_phase_shift,
/*12*/
    output wire x_pi_src_sel,
    output wire z_pi_src_sel,
    output wire [15:0] x_gain_reg,
    output wire [15:0] z_gain_reg,
/*13*/
    output wire [31:0] x_freq_reg,
    output wire [31:0] z_freq_reg,
/*14,15*/
    output wire [15:0] x_gain_scale,
    output wire [3:0] x_gain_shift,
    output wire [2:0] x_padding,
    output wire [15:0] z_gain_scale,
    output wire [3:0] z_gain_shift,
    output wire [2:0] z_padding,
    output wire [15:0] x_enc_scale,
    output wire [15:0] z_enc_scale,
    output wire [3:0] x_enc_shift,
    output wire [3:0] z_enc_shift,
/*16*/
    input [19:0] x_cordic_phase,
    input [15:0] x_cordic_mag,
    input [19:0] z_cordic_phase,
    input [15:0] z_cordic_mag,
/*17,18,19*/    
    input [31:0] x_ampMeanSquare,
    input [31:0] z_ampMeanSquare,
/*20,21*/
    input [15:0] x_lpf_re,
    input [15:0] x_lpf_im,
    input [15:0] z_lpf_re,
    input [15:0] z_lpf_im,
/*22,23*/
    output [1:0] sync_fifo_src_sel,
    output [3:0] enc_delay_sel,
    output [15:0] nco_enc_scale_reg_x,
    output [15:0] nco_enc_scale_reg_z,
/*24*/
    output        nco_enc_scale_sel,
/*25*/
    output [19:0] enc_phase_sft_z,
    output [19:0] enc_phase_sft_x
);

    wire [31:0] cfg_reg_0;
    wire [31:0] cfg_reg_1;
    wire [31:0] cfg_reg_2;
    wire [31:0] cfg_reg_3;
    wire [31:0] cfg_reg_4;
    wire [31:0] cfg_reg_5;
    wire [31:0] cfg_reg_6;
    wire [31:0] cfg_reg_7;
    wire [31:0] cfg_reg_8;
    wire [31:0] cfg_reg_9;
    wire [31:0] cfg_reg_10;
    wire [31:0] cfg_reg_11;
    wire [31:0] cfg_reg_12;
    wire [31:0] cfg_reg_13;
    wire [31:0] cfg_reg_14;
    wire [31:0] cfg_reg_15;
    wire [31:0] cfg_reg_16;
    wire [31:0] cfg_reg_17;
    wire [31:0] cfg_reg_18;
    wire [31:0] cfg_reg_19;
    wire [31:0] cfg_reg_20;
    wire [31:0] cfg_reg_21;
    wire [31:0] cfg_reg_22;
    wire [31:0] cfg_reg_23;
    wire [31:0] cfg_reg_24;
    wire [31:0] cfg_reg_25;
    wire [31:0] cfg_reg_26;
    wire [31:0] cfg_reg_27;
    wire [31:0] cfg_reg_28;
    wire [31:0] cfg_reg_29;
    wire [31:0] cfg_reg_30;


    assign cfg_reg_0 = configs[32*0 +: 32];
    assign cfg_reg_1 = configs[32*1 +: 32];
    assign cfg_reg_2 = configs[32*2 +: 32];
    assign cfg_reg_3 = configs[32*3 +: 32];
    assign cfg_reg_4 = configs[32*4 +: 32];
    assign cfg_reg_5 = configs[32*5 +: 32];
    assign cfg_reg_6 = configs[32*6 +: 32];
    assign cfg_reg_7 = configs[32*7 +: 32];
    assign cfg_reg_8 = configs[32*8 +: 32];
    assign cfg_reg_9 = configs[32*9 +: 32];
    assign cfg_reg_10 = configs[32*10 +: 32];
    assign cfg_reg_11 = configs[32*11 +: 32];
    assign cfg_reg_12 = configs[32*12 +: 32];
    assign cfg_reg_13 = configs[32*13 +: 32];
    assign cfg_reg_14 = configs[32*14 +: 32];
    assign cfg_reg_15 = configs[32*15 +: 32];
    assign cfg_reg_16 = configs[32*16 +: 32];
    assign cfg_reg_17 = configs[32*17 +: 32];
    assign cfg_reg_18 = configs[32*18 +: 32];
    assign cfg_reg_19 = configs[32*19 +: 32];
    assign cfg_reg_20 = configs[32*20 +: 32];
    assign cfg_reg_21 = configs[32*21 +: 32];
    assign cfg_reg_22 = configs[32*22 +: 32];
    assign cfg_reg_23 = configs[32*23 +: 32];
    assign cfg_reg_24 = configs[32*24 +: 32];
    assign cfg_reg_25 = configs[32*25 +: 32];
    assign cfg_reg_26 = configs[32*26 +: 32];
    assign cfg_reg_27 = configs[32*27 +: 32];
    assign cfg_reg_28 = configs[32*28 +: 32];
    assign cfg_reg_29 = configs[32*29 +: 32];
    assign cfg_reg_30 = configs[32*30 +: 32];

    wire [31:0] rd_reg_32;
    wire [31:0] rd_reg_33;
    wire [31:0] rd_reg_34;
    wire [31:0] rd_reg_35;
    wire [31:0] rd_reg_36;
    wire [31:0] rd_reg_37;
    wire [31:0] rd_reg_38;

    assign rd_reg_32 = {z_cordic_mag,x_cordic_mag};
    assign rd_reg_33 = {12'h0,x_cordic_phase};
    assign rd_reg_34 = {12'h0,z_cordic_phase};

    assign rd_reg_35 = x_ampMeanSquare;
    assign rd_reg_36 = z_ampMeanSquare;

    assign rd_reg_37 = {x_lpf_re,x_lpf_im};
    assign rd_reg_38 = {z_lpf_re,z_lpf_im};

    assign z_pi_src_sel = cfg_reg_0[31];    
    assign x_pi_src_sel = cfg_reg_0[30];
    assign interrupt_en = cfg_reg_0[27];
    assign fr_rst_delay = cfg_reg_0[26:25];
    assign nova_mode = cfg_reg_0[24];
    assign z_enc_input_width = cfg_reg_0[23:16];
    assign x_enc_input_width = cfg_reg_0[15:8];
    assign z_unwrapper_invert = cfg_reg_0[5];
    assign x_unwrapper_invert = cfg_reg_0[4];
    assign smpl_rate_sel = cfg_reg_0[3:2];
    assign z_axis_en = cfg_reg_0[1];
    assign x_axis_en = cfg_reg_0[0];

    assign x_base_freq = cfg_reg_1[23:16];
    assign x_target_gain = cfg_reg_1[14:0];

    assign z_base_freq = cfg_reg_2[23:16];
    assign z_target_gain = cfg_reg_2[14:0];

    assign x_ki_cfg_freq = cfg_reg_3[17:0];

    assign x_max_freq    = cfg_reg_4[23:16];
    assign x_kp_cfg_freq = cfg_reg_4[15:0];

    assign z_ki_cfg_freq = cfg_reg_5[17:0];

    assign z_max_freq    = cfg_reg_6[23:16];
    assign z_kp_cfg_freq = cfg_reg_6[15:0];

    assign x_kp_cfg_gain = cfg_reg_7[15:0];

    assign x_ki_cfg_gain = cfg_reg_8[17:0];

    assign x_kb_cfg_gain = cfg_reg_9[17:0];

    assign x_max_gain = cfg_reg_10[31:16];
    assign x_min_gain = cfg_reg_10[15:0];

    assign z_kp_cfg_gain = cfg_reg_11[15:0];

    assign z_ki_cfg_gain = cfg_reg_12[17:0];

    assign z_kb_cfg_gain = cfg_reg_13[17:0];

    assign z_max_gain = cfg_reg_14[31:16];
    assign z_min_gain = cfg_reg_14[15:0];

    assign z_gain_reg = cfg_reg_15[31:16];
    assign x_gain_reg = cfg_reg_15[15:0];

    assign x_freq_reg = cfg_reg_16;

    assign z_freq_reg = cfg_reg_17;

    assign x_padding   = cfg_reg_18[26:24];
    assign x_enc_shift = cfg_reg_18[19:16];
    assign x_enc_scale = cfg_reg_18[15:0];

    assign x_gain_shift = cfg_reg_19[19:16];
    assign x_gain_scale = cfg_reg_19[15:0];

    assign z_padding   = cfg_reg_20[26:24];
    assign z_enc_shift = cfg_reg_20[19:16];
    assign z_enc_scale = cfg_reg_20[15:0];

    assign z_gain_shift = cfg_reg_21[19:16];
    assign z_gain_scale = cfg_reg_21[15:0];

    assign x_phase_shift = cfg_reg_22[19:0];

    assign z_phase_shift = cfg_reg_23[19:0];

    assign sync_fifo_src_sel   = cfg_reg_24[9:8];
    assign enc_delay_sel       = cfg_reg_24[7:4];
    assign nco_enc_scale_sel   = cfg_reg_24[0];

    assign nco_enc_scale_reg_z = cfg_reg_25[31:16];
    assign nco_enc_scale_reg_x = cfg_reg_25[15:0];

    assign enc_phase_sft_x = cfg_reg_26[19:0];
    assign enc_phase_sft_z = cfg_reg_27[19:0];

endmodule
