`timescale 1 ns / 1 ps

module flt_coeff
(
    input clk,
    input rst_n,

    input wire [32*64-1:0] configs,

    output wire [25*4*2-1:0] x_dcr_flt_coeff,
    output wire [25*4*4-1:0] x_lpf_coeff,
    output wire [25*4-1:0]   x_gain_flt_coeff,

    output wire [25*4*2-1:0] z_dcr_flt_coeff,
    output wire [25*4*4-1:0] z_lpf_coeff,
    output wire [25*4-1:0]   z_gain_flt_coeff
);

    wire [31:0] config_reg_arr [0:63];

    genvar  jj;
    generate
        for (jj = 0; jj < 64; jj = jj + 1) begin
            assign config_reg_arr[jj] = configs[32*jj +: 32];
        end
    endgenerate

    assign x_dcr_flt_coeff[0*25 +: 25] = config_reg_arr[0][24:0];
    assign x_dcr_flt_coeff[1*25 +: 25] = config_reg_arr[1][24:0];
    assign x_dcr_flt_coeff[2*25 +: 25] = config_reg_arr[2][24:0];
    assign x_dcr_flt_coeff[3*25 +: 25] = config_reg_arr[3][24:0];
    assign x_dcr_flt_coeff[4*25 +: 25] = config_reg_arr[4][24:0];
    assign x_dcr_flt_coeff[5*25 +: 25] = config_reg_arr[5][24:0];
    assign x_dcr_flt_coeff[6*25 +: 25] = config_reg_arr[6][24:0];
    assign x_dcr_flt_coeff[7*25 +: 25] = config_reg_arr[7][24:0];
    assign x_lpf_coeff[0*25 +: 25] = config_reg_arr[8][24:0];
    assign x_lpf_coeff[1*25 +: 25] = config_reg_arr[9][24:0];
    assign x_lpf_coeff[2*25 +: 25] = config_reg_arr[10][24:0];
    assign x_lpf_coeff[3*25 +: 25] = config_reg_arr[11][24:0];
    assign x_lpf_coeff[4*25 +: 25] = config_reg_arr[12][24:0];
    assign x_lpf_coeff[5*25 +: 25] = config_reg_arr[13][24:0];
    assign x_lpf_coeff[6*25 +: 25] = config_reg_arr[14][24:0];
    assign x_lpf_coeff[7*25 +: 25] = config_reg_arr[15][24:0];
    assign x_lpf_coeff[8*25 +: 25] = config_reg_arr[16][24:0];
    assign x_lpf_coeff[9*25 +: 25] = config_reg_arr[17][24:0];
    assign x_lpf_coeff[10*25 +: 25] = config_reg_arr[18][24:0];
    assign x_lpf_coeff[11*25 +: 25] = config_reg_arr[19][24:0];
    assign x_lpf_coeff[12*25 +: 25] = config_reg_arr[20][24:0];
    assign x_lpf_coeff[13*25 +: 25] = config_reg_arr[21][24:0];
    assign x_lpf_coeff[14*25 +: 25] = config_reg_arr[22][24:0];
    assign x_lpf_coeff[15*25 +: 25] = config_reg_arr[23][24:0];
    assign x_gain_flt_coeff[0*25 +: 25] = config_reg_arr[24][24:0];
    assign x_gain_flt_coeff[1*25 +: 25] = config_reg_arr[25][24:0];
    assign x_gain_flt_coeff[2*25 +: 25] = config_reg_arr[26][24:0];
    assign x_gain_flt_coeff[3*25 +: 25] = config_reg_arr[27][24:0];

    assign z_dcr_flt_coeff[0*25 +: 25] = config_reg_arr[32][24:0];
    assign z_dcr_flt_coeff[1*25 +: 25] = config_reg_arr[33][24:0];
    assign z_dcr_flt_coeff[2*25 +: 25] = config_reg_arr[34][24:0];
    assign z_dcr_flt_coeff[3*25 +: 25] = config_reg_arr[35][24:0];
    assign z_dcr_flt_coeff[4*25 +: 25] = config_reg_arr[36][24:0];
    assign z_dcr_flt_coeff[5*25 +: 25] = config_reg_arr[37][24:0];
    assign z_dcr_flt_coeff[6*25 +: 25] = config_reg_arr[38][24:0];
    assign z_dcr_flt_coeff[7*25 +: 25] = config_reg_arr[39][24:0];
    assign z_lpf_coeff[0*25 +: 25] = config_reg_arr[40][24:0];
    assign z_lpf_coeff[1*25 +: 25] = config_reg_arr[41][24:0];
    assign z_lpf_coeff[2*25 +: 25] = config_reg_arr[42][24:0];
    assign z_lpf_coeff[3*25 +: 25] = config_reg_arr[43][24:0];
    assign z_lpf_coeff[4*25 +: 25] = config_reg_arr[44][24:0];
    assign z_lpf_coeff[5*25 +: 25] = config_reg_arr[45][24:0];
    assign z_lpf_coeff[6*25 +: 25] = config_reg_arr[46][24:0];
    assign z_lpf_coeff[7*25 +: 25] = config_reg_arr[47][24:0];
    assign z_lpf_coeff[8*25 +: 25] = config_reg_arr[48][24:0];
    assign z_lpf_coeff[9*25 +: 25] = config_reg_arr[49][24:0];
    assign z_lpf_coeff[10*25 +: 25] = config_reg_arr[50][24:0];
    assign z_lpf_coeff[11*25 +: 25] = config_reg_arr[51][24:0];
    assign z_lpf_coeff[12*25 +: 25] = config_reg_arr[52][24:0];
    assign z_lpf_coeff[13*25 +: 25] = config_reg_arr[53][24:0];
    assign z_lpf_coeff[14*25 +: 25] = config_reg_arr[54][24:0];
    assign z_lpf_coeff[15*25 +: 25] = config_reg_arr[55][24:0];
    assign z_gain_flt_coeff[0*25 +: 25] = config_reg_arr[56][24:0];
    assign z_gain_flt_coeff[1*25 +: 25] = config_reg_arr[57][24:0];
    assign z_gain_flt_coeff[2*25 +: 25] = config_reg_arr[58][24:0];
    assign z_gain_flt_coeff[3*25 +: 25] = config_reg_arr[59][24:0];

endmodule
