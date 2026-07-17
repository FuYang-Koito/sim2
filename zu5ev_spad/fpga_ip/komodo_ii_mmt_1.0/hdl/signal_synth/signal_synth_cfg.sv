`timescale 1 ns / 1 ps

module signal_synth_cfg
(
    input  logic clk,
    input  logic rst_n,

    input  logic [31:0] cfg_reg [0:38],

    output logic sig_synth_enb,
    output logic [1:0] smpl_rate_sel,
    output logic [1:0] waveform_sel,

    output logic        [31:0] ch1_nco_freq [0:5],
    output logic signed [19:0] ch1_phase_shift [0:5],
    output logic signed [15:0] ch1_freq_scale [0:5],
    output logic signed [15:0] ch1_output_scale,

    output logic        [31:0] ch2_nco_freq [0:5],
    output logic signed [19:0] ch2_phase_shift [0:5],
    output logic signed [15:0] ch2_freq_scale [0:5],
    output logic signed [15:0] ch2_output_scale,

    output logic [15:0] ch1_d_max,
    output logic [15:0] ch1_d_min,
    output logic [31:0] ch1_period,
    output logic [31:0] ch1_offset,

    output logic [15:0] ch2_d_max,
    output logic [15:0] ch2_d_min,
    output logic [31:0] ch2_period,
    output logic [31:0] ch2_offset
);

    assign sig_synth_enb = cfg_reg[0][0];
    assign smpl_rate_sel = cfg_reg[0][5:4];
    assign waveform_sel  = cfg_reg[0][9:8];
    
    assign ch1_nco_freq    = '{cfg_reg[1],cfg_reg[2],cfg_reg[3],cfg_reg[4],cfg_reg[5],cfg_reg[6]};
    assign ch1_phase_shift = '{cfg_reg[7][19:0],cfg_reg[8][19:0],cfg_reg[9][19:0],cfg_reg[10][19:0],cfg_reg[11][19:0],cfg_reg[12][19:0]};
    assign ch1_freq_scale  = '{cfg_reg[13][15:0],cfg_reg[13][31:16],cfg_reg[14][15:0],cfg_reg[14][31:16],cfg_reg[15][15:0],cfg_reg[15][31:16]};
    assign ch1_output_scale = cfg_reg[16][15:0];

    assign ch2_nco_freq    = '{cfg_reg[17],cfg_reg[18],cfg_reg[19],cfg_reg[20],cfg_reg[21],cfg_reg[22]};
    assign ch2_phase_shift = '{cfg_reg[23][19:0],cfg_reg[24][19:0],cfg_reg[25][19:0],cfg_reg[26][19:0],cfg_reg[27][19:0],cfg_reg[28][19:0]};
    assign ch2_freq_scale  = '{cfg_reg[29][15:0],cfg_reg[29][31:16],cfg_reg[30][15:0],cfg_reg[30][31:16],cfg_reg[31][15:0],cfg_reg[31][31:16]};
    assign ch2_output_scale = cfg_reg[32][15:0];

    assign ch1_d_max = cfg_reg[33][31:16];
    assign ch1_d_min = cfg_reg[33][15:0];
    assign ch1_period = cfg_reg[34];
    assign ch1_offset = cfg_reg[35];

    assign ch2_d_max = cfg_reg[36][31:16];
    assign ch2_d_min = cfg_reg[36][15:0];
    assign ch2_period = cfg_reg[37];
    assign ch2_offset = cfg_reg[38];

endmodule
