module mmt_top
(
    input clk,
    input rst_n,
    input srst,

    input [1:0] smpl_rate_sel,

    input glbl_vld_en,

    input unwrapper_invert,
    input [7:0] encoder_input_width,

    input [15:0] kp_cfg_freq,
    input [17:0] ki_cfg_freq,
    input [7:0] upper_bound_freq,

    input [15:0] kp_cfg_gain,
    input [17:0] ki_cfg_gain,
    input [17:0] kb_cfg_gain,
    input [15:0] upper_bound_gain,
    input [15:0] lower_bound_gain,

    input [14:0] target_gain,

    input [25*2*4-1:0] dcr_flt_coeff,
    input [25*4*4-1:0] lpf_re_coeff,
    input [25*4*4-1:0] lpf_im_coeff,
    input [25*4-1:0] gain_flt_coeff,

    input [7:0] nco_base_freq,
    output [19:0] nco_phase,

    input [19:0] motor_phase_shift,

    input pi_src_sel,
    input signed [15:0] gain_reg,
    input signed [31:0] freq_reg,

    output wire signed [15:0] lpf_re,
    output wire signed [15:0] lpf_im,

    output wire signed [19:0] cordic_phase_o,
    output wire signed [15:0] cordic_mag_o,
    
    output [31:0] ampMeanSquare,
    
    input signed [15:0] gain_scale,
    input signed [15:0] enc_scale,
    input [2:0] padding,
    input [3:0] gain_shift,
    input [3:0] enc_shift,

    input [19:0] enc_phase_sft,

    input [11:0] encoder_data,

    input [1:0] sync_fifo_src_sel,  
    //0 - RAW encoder, 1 -  Unwrapped encoder, 2 - DC removed, 3 - NCO output
    input [3:0] enc_delay_sel,

    input [15:0] nco_enc_scale_reg,
    input nco_enc_scale_sel,
    //0 - Amplitude extracted from encoder, 1 - Register controlled scaling
    output wire [15:0] sync_fifo_enc_data,

    output signed [15:0] motor_drive_o,
    output motor_drive_vld,
    
    output wire vld_50Hz
);

    wire vld_1KHz, vld_10KHz, vld_20KHz, vld_40KHz;
    wire vld_fast_domain;

    wire signed [15:0] unwrapped_data;
    wire signed [15:0] dcr_flt_data;
    wire signed [31:0] pi_freq_out;
    wire signed [15:0] pi_gain_out;
    wire signed [15:0] nco_re, nco_im;
    wire signed [15:0] nco_mixed_re, nco_mixed_im;
    wire signed [15:0] lpf_re_data;
    wire signed [15:0] lpf_im_data;
//    wire signed [23:0] lpf_re_data_sft;
//    wire signed [23:0] lpf_im_data_sft;

    wire signed [23:0] gain_flt_data;
    wire signed [16:0] gain_mixer_re;
    wire signed [16:0] gain_mixer_im;

    wire signed [16:0] motor_drive_shifted;

    wire signed [15:0] pi_gain_in;
    wire signed [31:0] pi_freq_in;
    wire signed [31:0] gain_scaled;

    wire signed [15:0] nco_enc_scaling;
    wire signed [31:0] nco_enc_scaled;
    wire signed [15:0] nco_re_phase_sft;
    wire signed [15:0] nco_enc_sft;

    wire [15:0] sync_fifo_enc;
    
    assign gain_scaled = (pi_gain_out * gain_scale) >>> gain_shift;
   
    assign motor_drive_o = motor_drive_shifted >> 1;

    assign vld_fast_domain = (smpl_rate_sel == 2'b00) ? vld_10KHz :
                             (smpl_rate_sel == 2'b01) ? vld_20KHz : vld_40KHz;
                             
    assign motor_drive_vld = vld_fast_domain;

    assign pi_gain_in = pi_src_sel ? gain_reg : gain_scaled[15:0];
    assign pi_freq_in = pi_src_sel ? freq_reg : pi_freq_out;

    assign nco_enc_scaling = nco_enc_scale_sel ? nco_enc_scale_reg : cordic_mag_o;
    assign nco_enc_scaled = nco_re_phase_sft * nco_enc_scaling;
    assign nco_enc_sft = nco_enc_scaled >>> 16;

    assign sync_fifo_enc = (sync_fifo_src_sel == 2'b00) ? {4'b0,encoder_data} :
                           (sync_fifo_src_sel == 2'b01) ? unwrapped_data :
                           (sync_fifo_src_sel == 2'b10) ? dcr_flt_data : nco_enc_sft;

    cordic_p2r_pipeline #(
        .DWIDTH (16),
        .STG (15),
        .PHASE_W (20)
    ) u_enc_shft (
        .clk     (clk),
        .rst_n   (rst_n),
        .srst    (srst),

        .x_re_i  (nco_re),
        .x_im_i  (nco_im),
        .x_vld_i (vld_fast_domain),
        .phase_i (enc_phase_sft),

        .x_re_o  (nco_re_phase_sft),
        .x_im_o  (),
        .x_vld_o ()
    );

    delay_ff #(
        .DWIDTH (16)
    ) u_encoder_delay (
        .clk       (clk),
        .rst_n     (rst_n),
        .srst      (srst),
        .data_i    (sync_fifo_enc),
        .vld_i     (vld_fast_domain),
        .delay_sel (enc_delay_sel),
        .data_o    (sync_fifo_enc_data)
    );

    sampling_ctrl u_sampling_ctrl 
    (
        .clk       (clk),
        .rst_n     (rst_n),
        .srst      (srst),
        .enable    (glbl_vld_en),
        .vld_50Hz  (vld_50Hz),
        .vld_1KHz  (vld_1KHz),
        .vld_10KHz (vld_10KHz),
        .vld_20KHz (vld_20KHz),
        .vld_40KHz (vld_40KHz)
    );

    encoder_unwrp u_encoder_unwrp
    (
        .clk          (clk),
        .rst_n        (rst_n),
        .srst         (srst),

        .invert       (unwrapper_invert),
        
        .input_width  (encoder_input_width),
        .scale_factor (enc_scale),
        .scale_shift  (enc_shift),

        .in_data      (encoder_data),
        .in_vld       (vld_40KHz),

        .out_data     (unwrapped_data)
    );

    dc_removal_flt #(
        .DWIDTH (24),
        .CW (25),
        .CW_F (23),
        .GW_F (23),
        .FLT_CNT (2)
    ) u_dc_removal (
        .clk    (clk),
        .rst_n  (rst_n),
        .srst   (srst),
        .enb    (1'b1),
        .coeff  (dcr_flt_coeff),
        .data_i (unwrapped_data),
        .vld_1KHz (vld_1KHz),
        .data_o (dcr_flt_data)
    );
    
    amplitude_cal #(
        .DWIDTH (16),
        .SAMPLE_BIT_W (10)
    ) u_amp_cal (
        .clk (clk),
        .rst_n (rst_n),
        .srst (srst),
        .data_i (dcr_flt_data),
        .vld_i (vld_fast_domain),
        .ampMeanSquare (ampMeanSquare)
    );
        
    nco_mixer #(
        .DWIDTH (16),
        .RESULT_SFT (14)
    ) u_nco_mixer (
        .clk     (clk),
        .rst_n   (rst_n),
        .srst    (srst),

        .padding (padding),
        
        .i_re_a	 (dcr_flt_data),
        
        .i_re_b  (nco_re),
        .i_im_b  (nco_im),

        .o_re    (nco_mixed_re),
        .o_im    (nco_mixed_im)
    );

    iir_flt #(
        .DWIDTH (16),
        .CW (25),
        .CW_F (23),
        .GW_F (23),
        .FLT_CNT (4),
        .SFT  (8)
    ) u_envlp_lpf_re (
        .clk    (clk),
        .rst_n  (rst_n),
        .srst   (srst),
        .enb    (1'b1),
        .coeff  (lpf_re_coeff),
        .data_i (nco_mixed_re),
        .vld_i  (vld_fast_domain),
        .data_o (lpf_re_data)
    );

    iir_flt #(
        .DWIDTH (16),
        .CW (25),
        .CW_F (23),
        .GW_F (23),
        .FLT_CNT (4),
        .SFT  (8)
    ) u_envlp_lpf_im (
        .clk    (clk),
        .rst_n  (rst_n),
        .srst   (srst),
        .enb    (1'b1),
        .coeff  (lpf_im_coeff),
        .data_i (nco_mixed_im),
        .vld_i  (vld_fast_domain),
        .data_o (lpf_im_data)
    );

    assign lpf_re = lpf_re_data;
    assign lpf_im = lpf_im_data;

    pi_top #(
        .DWIDTH (16)
    ) u_pi_top(
        .clk            (clk),
        .rst_n          (rst_n),
        .srst           (srst),

        .kp_cfg_freq    (kp_cfg_freq),
        .ki_cfg_freq    (ki_cfg_freq),

        .upper_bound_freq (upper_bound_freq),

        .kp_cfg_gain    (kp_cfg_gain),
        .ki_cfg_gain    (ki_cfg_gain),
        .kb_cfg_gain    (kb_cfg_gain),

        .upper_bound_gain   (upper_bound_gain),
        .lower_bound_gain   (lower_bound_gain),

        .target_gain    (target_gain),
        .padding        (padding),

        .d_re_i         (lpf_re),
        .d_im_i         (lpf_im),
        .vld_i          (vld_50Hz),

        .cordic_phase_o (cordic_phase_o),
        .cordic_mag_o   (cordic_mag_o),

        .freqOut        (pi_freq_out),

        .ampOut         (pi_gain_out)
    );

    nco #(
        .DWIDTH (16),
        .PHASE_W (20)
    ) u_nco (
        .clk           (clk),
        .rst_n         (rst_n),
        .srst          (srst),
        .smpl_rate_sel (smpl_rate_sel),
        .freq_offset   (pi_freq_in[28:0]),
        .base_freq     (nco_base_freq),
        .phi_reg       (nco_phase),
        .vld_i         (vld_fast_domain),
        .d_re_o        (nco_re),
        .d_im_o        (nco_im)
    );

    wire signed [23:0] gain_flt_data_sft = gain_flt_data >>> 8;

    biquad_flt #(
        .DWIDTH (24),
        .CW (25),
        .CW_F (23),
        .GW_F (23)
    ) u_gain_flt (
        .clk     (clk),
        .rst_n   (rst_n),
        .srst    (srst),
        .coeff_i (gain_flt_coeff),
        .data_i  ({pi_gain_in,8'b0}),
        .vld_i   (vld_fast_domain),
        .data_o  (gain_flt_data),
        .vld_o   ()
    );

    mixer #(
        .DWIDTH (17),
        .RESULT_SFT (14)
    ) u_gain_mixer (
        .clk    (clk),
        .rst_n  (rst_n),
        .srst   (srst),

        .i_re_a (gain_flt_data_sft[16:0]),
        
        .i_re_b ({nco_re[15],nco_re}),
        .i_im_b ({nco_im[15],nco_im}),

        .o_re (gain_mixer_re),
        .o_im (gain_mixer_im)
    );

    cordic_p2r_pipeline #(
        .DWIDTH (17),
        .STG (15),
        .PHASE_W (20)
    ) u_phase_shft (
        .clk (clk),
        .rst_n (rst_n),
        .srst  (srst),

        .x_re_i (gain_mixer_re),
        .x_im_i (gain_mixer_im),
        .x_vld_i (vld_fast_domain),
        .phase_i (motor_phase_shift),

        .x_re_o (motor_drive_shifted),
        .x_im_o (),
        .x_vld_o ()
    );

endmodule
