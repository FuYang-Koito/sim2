`timescale 1 ns / 1 ps

module mmt_wrapper
(
    input clk,
    input rst_n,
    input srst,
//
//Configuration ports
    input wire [32*64-1:0] flt_coeff_configs,
    input wire [32*32-1:0] mmt_configs,
//
//Data ports
    input [11:0] i_x_encoder_data,
    input [11:0] i_z_encoder_data,

    output wire [11:0] o_x_drive,
    output wire o_x_drive_vld,

    output wire [11:0] o_z_drive,
    output wire o_z_drive_vld,

    output wire [1:0] quad_id,
    
    output wire vld_50Hz_int,

    output wire [15:0] fr_rst_x_axis,
    output wire [15:0] fr_rst_z_axis
);

    wire [1:0] smpl_rate_sel;
    wire nova_mode;
    wire int_en;
    wire x_glbl_vld_en,z_glbl_vld_en;

    wire x_unwrapper_invert;
    wire [7:0] x_encoder_input_width;

    wire [15:0] x_kp_cfg_freq;
    wire [17:0] x_ki_cfg_freq;
    wire [7:0] x_upper_bound_freq;

    wire [15:0] x_kp_cfg_gain;
    wire [17:0] x_ki_cfg_gain;
    wire [17:0] x_kb_cfg_gain;
    wire [15:0] x_upper_bound_gain;
    wire [15:0] x_lower_bound_gain;

    wire [14:0] x_target_gain;

    wire [25*2*4-1:0] x_dcr_flt_coeff;
    wire [25*4*4-1:0] x_lpf_coeff;
    wire [25*4-1:0] x_gain_flt_coeff;

    wire [7:0] x_nco_base_freq;

    wire [19:0] x_motor_phase_shift;
//
    wire z_unwrapper_invert;
    wire [7:0] z_encoder_input_width;

    wire [15:0] z_kp_cfg_freq;
    wire [17:0] z_ki_cfg_freq;
    wire [7:0] z_upper_bound_freq;
    wire [7:0] z_lower_bound_freq;

    wire [15:0] z_kp_cfg_gain;
    wire [17:0] z_ki_cfg_gain;
    wire [17:0] z_kb_cfg_gain;
    wire [15:0] z_upper_bound_gain;
    wire [15:0] z_lower_bound_gain;

    wire [14:0] z_target_gain;

    wire [25*2*4-1:0] z_dcr_flt_coeff;
    wire [25*4*4-1:0] z_lpf_coeff;
    wire [25*4-1:0] z_gain_flt_coeff;

    wire [7:0] z_nco_base_freq;

    wire [19:0] z_motor_phase_shift;
    
    wire [31:0] cfg_r_data_reg;
    wire [24:0] cfg_r_data_coeff;
    
    wire [15:0] x_mmt_out,z_mmt_out;
    wire x_pi_src_sel, z_pi_src_sel;
    wire [15:0] x_gain_reg, z_gain_reg;
    wire [31:0] x_freq_reg, z_freq_reg;
    
    wire [15:0] x_gain_scale, z_gain_scale;
    wire [3:0] x_gain_shift, z_gain_shift;
    wire [15:0] x_enc_scale, z_enc_scale;
    wire [2:0] x_padding, z_padding;
    wire [3:0] x_enc_shift, z_enc_shift;

    wire [19:0] x_nco_phase, z_nco_phase;

    wire [12:0] nova_data;
    wire [11:0] x_drive_data;
    
    wire [15:0] x_lpf_re, x_lpf_im;
    wire [15:0] z_lpf_re, z_lpf_im;

    wire [19:0] x_cordic_phase, z_cordic_phase;
    wire [15:0] x_cordic_mag, z_cordic_mag;
    
    wire [31:0] x_ampMeanSquare,z_ampMeanSquare;
    
    wire [1:0] fr_rst_delay;
    wire x_vld_50Hz,z_vld_50Hz;

    wire [1:0] sync_fifo_src_sel;
    wire [3:0] enc_delay_sel;
    wire [15:0] nco_enc_scale_reg_x, nco_enc_scale_reg_z;

    wire nco_enc_scale_sel;
    wire dac_drive_src_sel;
    wire [11:0] dac_drive_reg_x, dac_drive_reg_z;

    wire [31:0] enc_reg_x;
    wire [15:0] enc_reg_z;
    wire [15:0] mmt_enc_data_x, mmt_enc_data_z;

    wire [19:0] enc_phase_sft_x, enc_phase_sft_z;
    
    assign x_drive_data = (x_mmt_out >>> 4) + 12'd2048;
    assign o_x_drive = nova_mode ? nova_data[11:0] : x_drive_data;
    assign o_z_drive = (z_mmt_out >>> 4) + 12'd2048;

    assign nova_data = (({12{x_glbl_vld_en}} & x_drive_data) + ({12{z_glbl_vld_en}} & o_z_drive)) >> (x_glbl_vld_en & z_glbl_vld_en);

    assign fr_rst_x_axis = mmt_enc_data_x;
    assign fr_rst_z_axis = mmt_enc_data_z;
    
    int_ctrl u_int_ctrl
    (
        .clk (clk),
        .rst_n (rst_n),
        .srst (srst),
        .rd_en (cfg_rd_en),
        .int_en (int_en),
        .addr (cfg_addr),
        .vld_50Hz (x_vld_50Hz | z_vld_50Hz),
        .vld_50Hz_int (vld_50Hz_int)
    );

    flt_coeff u_flt_coeff
    (
        .clk              (clk),
        .rst_n            (rst_n),

        .configs          (flt_coeff_configs),

        .x_dcr_flt_coeff  (x_dcr_flt_coeff),
        .x_lpf_coeff      (x_lpf_coeff),
        .x_gain_flt_coeff (x_gain_flt_coeff),

        .z_dcr_flt_coeff  (z_dcr_flt_coeff),
        .z_lpf_coeff      (z_lpf_coeff),
        .z_gain_flt_coeff (z_gain_flt_coeff)
    );

    mmt_cfg u_mmt_cfg
    (
        .clk                (clk),
        .rst_n              (rst_n),

        .configs            (mmt_configs),

        .x_axis_en          (x_glbl_vld_en),
        .z_axis_en          (z_glbl_vld_en),

        .smpl_rate_sel      (smpl_rate_sel),

        .x_unwrapper_invert (x_unwrapper_invert),
        .z_unwrapper_invert (z_unwrapper_invert),

        .x_enc_input_width  (x_encoder_input_width),
        .z_enc_input_width  (z_encoder_input_width),

        .nova_mode          (nova_mode),
        .interrupt_en       (int_en),
        
        .fr_rst_delay       (fr_rst_delay),

        .x_target_gain      (x_target_gain),
        .x_base_freq        (x_nco_base_freq),
        .z_target_gain      (z_target_gain),
        .z_base_freq        (z_nco_base_freq),

        .x_kp_cfg_freq      (x_kp_cfg_freq),
        .x_ki_cfg_freq      (x_ki_cfg_freq),
        .x_max_freq         (x_upper_bound_freq),

        .z_kp_cfg_freq      (z_kp_cfg_freq),
        .z_ki_cfg_freq      (z_ki_cfg_freq),
        .z_max_freq         (z_upper_bound_freq),

        .x_kp_cfg_gain      (x_kp_cfg_gain),
        .x_ki_cfg_gain      (x_ki_cfg_gain),
        .x_kb_cfg_gain      (x_kb_cfg_gain),
        .x_max_gain         (x_upper_bound_gain),
        .x_min_gain         (x_lower_bound_gain),

        .z_kp_cfg_gain      (z_kp_cfg_gain),
        .z_ki_cfg_gain      (z_ki_cfg_gain),
        .z_kb_cfg_gain      (z_kb_cfg_gain),
        .z_max_gain         (z_upper_bound_gain),
        .z_min_gain         (z_lower_bound_gain),
        
        .x_pi_src_sel       (x_pi_src_sel),
        .z_pi_src_sel       (z_pi_src_sel),
        .x_gain_reg         (x_gain_reg),
        .z_gain_reg         (z_gain_reg),
        .x_freq_reg         (x_freq_reg),
        .z_freq_reg         (z_freq_reg),
        
        .x_lpf_re           (x_lpf_re),
        .x_lpf_im           (x_lpf_im),
        .z_lpf_re           (z_lpf_re),
        .z_lpf_im           (z_lpf_im),

        .x_cordic_phase     (x_cordic_phase),
        .x_cordic_mag       (x_cordic_mag),
        .z_cordic_phase     (z_cordic_phase),
        .z_cordic_mag       (z_cordic_mag),
        
        .x_ampMeanSquare    (x_ampMeanSquare),
        .z_ampMeanSquare    (z_ampMeanSquare),

        .x_phase_shift      (x_motor_phase_shift),
        .z_phase_shift      (z_motor_phase_shift),
        
        .x_gain_scale       (x_gain_scale),
        .x_gain_shift       (x_gain_shift),
        .x_padding          (x_padding),
        .x_enc_shift        (x_enc_shift),
        .x_enc_scale        (x_enc_scale),

        .z_gain_scale       (z_gain_scale),
        .z_gain_shift       (z_gain_shift),
        .z_padding          (z_padding),
        .z_enc_shift        (z_enc_shift),
        .z_enc_scale        (z_enc_scale),

        .sync_fifo_src_sel  (sync_fifo_src_sel),
        .enc_delay_sel      (enc_delay_sel),
        .nco_enc_scale_reg_x  (nco_enc_scale_reg_x),
        .nco_enc_scale_reg_z  (nco_enc_scale_reg_z),

        .nco_enc_scale_sel  (nco_enc_scale_sel),
        
        .enc_phase_sft_z (enc_phase_sft_z),
        .enc_phase_sft_x (enc_phase_sft_x)
    );

    quad_id #(
        .PHASE_W (20)
    ) u_quad_id (
        .clk     (clk),
        .rst_n   (rst_n),
        .srst    (srst),

        .phase_x (x_nco_phase),
        .phase_z (z_nco_phase),
        
        .quad_id (quad_id)
    );

    mmt_top u_x_axis_mmt
    (
        .clk                (clk),
        .rst_n              (rst_n),
        .srst               (srst),
        
        .target_gain        (x_target_gain),
        .nco_base_freq      (x_nco_base_freq),
        .nco_phase          (x_nco_phase),

        .glbl_vld_en        (x_glbl_vld_en),
        .smpl_rate_sel      (smpl_rate_sel),
        .unwrapper_invert   (x_unwrapper_invert),
        .encoder_input_width (x_encoder_input_width),

        .kp_cfg_freq        (x_kp_cfg_freq),
        .ki_cfg_freq        (x_ki_cfg_freq),
        .upper_bound_freq   (x_upper_bound_freq),

        .kp_cfg_gain        (x_kp_cfg_gain),
        .ki_cfg_gain        (x_ki_cfg_gain),
        .kb_cfg_gain        (x_kb_cfg_gain),
        .upper_bound_gain   (x_upper_bound_gain),
        .lower_bound_gain   (x_lower_bound_gain),

        .dcr_flt_coeff      (x_dcr_flt_coeff),
        .lpf_re_coeff       (x_lpf_coeff),
        .lpf_im_coeff       (x_lpf_coeff),
        .gain_flt_coeff     (x_gain_flt_coeff),
        .motor_phase_shift  (x_motor_phase_shift),
        
        .lpf_re             (x_lpf_re),
        .lpf_im             (x_lpf_im),

        .pi_src_sel         (x_pi_src_sel),
        .gain_reg           (x_gain_reg),
        .freq_reg           (x_freq_reg),
        
        .cordic_phase_o     (x_cordic_phase),
        .cordic_mag_o       (x_cordic_mag),
        
        .gain_scale         (x_gain_scale),
        .gain_shift         (x_gain_shift),
        .enc_scale          (x_enc_scale),
        .enc_shift          (x_enc_shift),
        .padding            (x_padding),
        
        .ampMeanSquare      (x_ampMeanSquare),

        .encoder_data       (i_x_encoder_data),
        
        .vld_50Hz           (x_vld_50Hz),

        .motor_drive_o      (x_mmt_out),
        .motor_drive_vld    (o_x_drive_vld),

        .sync_fifo_enc_data (mmt_enc_data_x),
        .sync_fifo_src_sel  (sync_fifo_src_sel),
        .enc_delay_sel      (enc_delay_sel),
        .nco_enc_scale_reg  (nco_enc_scale_reg_x),
        .nco_enc_scale_sel  (nco_enc_scale_sel),
        .enc_phase_sft      (enc_phase_sft_x)
    );

    mmt_top u_z_axis_mmt
    (
        .clk                (clk),
        .rst_n              (rst_n),
        .srst               (srst),
        
        .target_gain        (z_target_gain),
        .nco_base_freq      (z_nco_base_freq),
        .nco_phase          (z_nco_phase),
        
        .glbl_vld_en        (z_glbl_vld_en),
        .smpl_rate_sel      (smpl_rate_sel),
        .unwrapper_invert   (z_unwrapper_invert),
        .encoder_input_width (z_encoder_input_width),
        
        .kp_cfg_freq        (z_kp_cfg_freq),
        .ki_cfg_freq        (z_ki_cfg_freq),
        .upper_bound_freq   (z_upper_bound_freq),
        
        .kp_cfg_gain        (z_kp_cfg_gain),
        .ki_cfg_gain        (z_ki_cfg_gain),
        .kb_cfg_gain        (z_kb_cfg_gain),
        .upper_bound_gain   (z_upper_bound_gain),
        .lower_bound_gain   (z_lower_bound_gain),
        
        .dcr_flt_coeff      (z_dcr_flt_coeff),
        .lpf_re_coeff       (z_lpf_coeff),
        .lpf_im_coeff       (z_lpf_coeff),
        .gain_flt_coeff     (z_gain_flt_coeff),
        .motor_phase_shift  (z_motor_phase_shift),

        .lpf_re             (z_lpf_re),
        .lpf_im             (z_lpf_im),
        
        .pi_src_sel         (z_pi_src_sel),
        .gain_reg           (z_gain_reg),
        .freq_reg           (z_freq_reg),
        
        .cordic_phase_o     (z_cordic_phase),
        .cordic_mag_o       (z_cordic_mag),
        
        .gain_scale         (z_gain_scale),
        .gain_shift         (z_gain_shift),
        .enc_scale          (z_enc_scale),
        .enc_shift          (z_enc_shift),
        .padding            (z_padding),
        
        .ampMeanSquare      (z_ampMeanSquare),

        .encoder_data       (i_z_encoder_data),    
        
        .vld_50Hz           (z_vld_50Hz),

        .motor_drive_o      (z_mmt_out),
        .motor_drive_vld    (o_z_drive_vld),
        .sync_fifo_enc_data (mmt_enc_data_z),
        .sync_fifo_src_sel  (sync_fifo_src_sel),
        .enc_delay_sel      (enc_delay_sel),
        .nco_enc_scale_reg  (nco_enc_scale_reg_z),
        .nco_enc_scale_sel  (nco_enc_scale_sel),
        .enc_phase_sft      (enc_phase_sft_z)
    );

endmodule
