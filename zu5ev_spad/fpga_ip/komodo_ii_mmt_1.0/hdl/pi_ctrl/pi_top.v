module pi_top
#(parameter DWIDTH = 16)
(
    input clk,
    input rst_n,
    input srst,

    input [15:0] kp_cfg_freq,
    input [17:0] ki_cfg_freq,
    input [7:0] upper_bound_freq,

    input [15:0] kp_cfg_gain,
    input [17:0] ki_cfg_gain,
    input [17:0] kb_cfg_gain,
    input [15:0] upper_bound_gain,
    input [15:0] lower_bound_gain,

    input [14:0] target_gain,
    input [2:0] padding,

    input signed [DWIDTH-1:0] d_re_i,
    input signed [DWIDTH-1:0] d_im_i,
    input vld_i,
    
    output signed [19:0] cordic_phase_o,
    output signed [DWIDTH-1:0] cordic_mag_o,

    output signed [31:0] freqOut,

    output signed [15:0] ampOut
);

    //wire signed [19:0] cordic_phase_o;
    //wire signed [DWIDTH-1:0] cordic_mag_o;
    wire signed [15:0] ampError;
    wire signed [DWIDTH-1:0] mag_shifted;

    wire err_vld;

//    assign ampError = $signed(target_gain) - (cordic_mag_o >>> 3);
    assign mag_shifted = cordic_mag_o >>> padding;
    assign ampError = $signed(target_gain) - mag_shifted;
    //assign ampError = $signed(target_gain) - (cordic_mag_o <<< 1) >>> padding;

    phase_angle #(
        .DWIDTH (DWIDTH),
        .STG (15),
        .PHASE_W (20)
    ) u_cordic_ang (
        .clk         (clk),
        .rst_n       (rst_n),
        .srst        (srst),
        
        .x_re_i      (d_re_i),
        .x_im_i      (d_im_i),
        .x_vld_i     (vld_i),

        .phase_o     (cordic_phase_o),
        .mag_o       (cordic_mag_o),
        .phase_vld_o (err_vld)
    );

    pi_freq u_pi_freq
    (
        .clk        (clk),
        .rst_n      (rst_n),
        .srst       (srst),

        .kp_cfg     (kp_cfg_freq),
        .ki_cfg     (ki_cfg_freq),
        .max_output_cfg (upper_bound_freq),
   
        .phaseError (-cordic_phase_o),
   
        .err_vld_i  (err_vld),

        .freqOut    (freqOut)
    );

    pi_gain u_pi_gain
    (
        .clk        (clk),
        .rst_n      (rst_n),
        .srst       (srst),

        .kp_cfg     (kp_cfg_gain),
        .ki_cfg     (ki_cfg_gain),
        .kb_cfg     (kb_cfg_gain),
        .max_output_cfg (upper_bound_gain),
        .min_output_cfg (lower_bound_gain),

        .ampError   (ampError),
        .err_vld_i  (err_vld),

        .ampOut     (ampOut)
    );

endmodule
