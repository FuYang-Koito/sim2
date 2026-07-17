
`timescale 1 ns / 1 ps

module signal_synth_top
(
    input  logic clk,
    input  logic rst_n,
    input  logic srst,

    // config
    input  logic [1:0] smpl_rate_sel,
    input  logic sig_synth_enb,

    input  logic [1:0] waveform_sel,

    input  logic        [31:0] ch1_nco_freq [0:5],
    input  logic signed [19:0] ch1_phase_shift [0:5],
    input  logic signed [15:0] ch1_freq_scale [0:5],
    input  logic signed [15:0] ch1_output_scale,

    input  logic        [31:0] ch2_nco_freq [0:5],
    input  logic signed [19:0] ch2_phase_shift [0:5],
    input  logic signed [15:0] ch2_freq_scale [0:5],
    input  logic signed [15:0] ch2_output_scale,

    input  logic [15:0] ch1_d_max,
    input  logic [15:0] ch1_d_min,
    input  logic [31:0] ch1_period,
    input  logic [31:0] ch1_offset,
    
    input  logic [15:0] ch2_d_max,
    input  logic [15:0] ch2_d_min,
    input  logic [31:0] ch2_period,
    input  logic [31:0] ch2_offset,

    output logic sig_gen_vld,

    output logic signed [15:0] ch1_sig_out,
    output logic signed [15:0] ch2_sig_out
);

    logic [15:0] ch1_square_wave;
    logic [15:0] ch2_square_wave;
    logic signed [15:0] ch1_sig_gen;
    logic signed [15:0] ch2_sig_gen;

    assign ch1_sig_out = waveform_sel[0] ? $signed(ch1_square_wave) : ch1_sig_gen;
    assign ch2_sig_out = waveform_sel[1] ? $signed(ch2_square_wave) : ch1_sig_gen;

    vld_gen #(
        .SYS_CLK   (100_000_000),
        .SMPL_RATE (5000)
    ) u_vld_gen (
        .clk           (clk),
        .rst_n         (rst_n),
        .srst          (srst),
        .smpl_rate_sel (smpl_rate_sel),
        .enb           (sig_synth_enb),
        .vld_o         (sig_gen_vld)
    );

    signal_synth #(
        .DWIDTH           (16),
        .BASE_SAMPLE_FREQ (5000),
        .NCO_CNT          (6)
    ) u_signal_synth_ch1 (
        .clk           (clk),
        .rst_n         (rst_n),
        .srst          (srst),
        .smpl_rate_sel (smpl_rate_sel),
        .vld_i         (sig_gen_vld),
        .nco_freq      (ch1_nco_freq),
        .phase_shift   (ch1_phase_shift),
        .freq_scale    (ch1_freq_scale),
        .output_scale  (ch1_output_scale),
        .d_im_o        (ch1_sig_gen)
    );

    signal_synth #(
        .DWIDTH           (16),
        .BASE_SAMPLE_FREQ (5000),
        .NCO_CNT          (6)
    ) u_signal_synth_ch2 (
        .clk           (clk),
        .rst_n         (rst_n),
        .srst          (srst),
        .smpl_rate_sel (smpl_rate_sel),
        .vld_i         (sig_gen_vld),
        .nco_freq      (ch2_nco_freq),
        .phase_shift   (ch2_phase_shift),
        .freq_scale    (ch2_freq_scale),
        .output_scale  (ch2_output_scale),
        .d_im_o        (ch2_sig_gen)
    ); 

    square_wave_gen u_square_wave_gen_ch1
    (
        .clk    (clk),
        .rst_n  (rst_n),
        .d_max  (ch1_d_max),
        .d_min  (ch1_d_min),
        .period (ch1_period),
        .offset (ch1_offset),
        .wave_o (ch1_square_wave)
    );

    square_wave_gen u_square_wave_gen_ch2
    (
        .clk    (clk),
        .rst_n  (rst_n),
        .d_max  (ch2_d_max),
        .d_min  (ch2_d_min),
        .period (ch2_period),
        .offset (ch2_offset),
        .wave_o (ch2_square_wave)
    );

endmodule
