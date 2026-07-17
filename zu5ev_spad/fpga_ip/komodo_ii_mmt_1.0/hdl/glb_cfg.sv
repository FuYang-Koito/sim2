`timescale 1 ns / 1 ps

module glb_cfg
(
    input  logic clk,
    input  logic rst_n,

    input  logic [32*8-1:0] configs,
/*0*/
    output logic srst,
    output logic mode_sel,
/*1*/
    output logic dac_src_sel_ch1,
    output logic dac_src_sel_ch2,
/*2*/
    output logic [11:0] dac_offset,
/*3*/
    output logic [11:0] dac_drv_reg_ch1,
    output logic [11:0] dac_drv_reg_ch2,
/*4*/
    output logic fr_rst_src_sel_ch1,
    output logic fr_rst_src_sel_ch2,
/*5,6*/
    output logic [31:0] sync_fifo_write_ch1,
    output logic [31:0] sync_fifo_write_ch2,
/*7*/
    output logic [4:0] enc_bit_shift_x,
    output logic [4:0] enc_bit_shift_z
);

    logic [31:0] cfg_reg [0:7];

    genvar jj;
    generate
        for (jj = 0; jj < 8; jj = jj + 1) begin
            assign cfg_reg[jj] = configs[32*jj +: 32];
        end
    endgenerate

    assign srst = cfg_reg[0][0];
    assign mode_sel = cfg_reg[0][16];

    assign dac_src_sel_ch1 = cfg_reg[1][0];
    assign dac_src_sel_ch2 = cfg_reg[1][1];
    
    assign dac_offset = cfg_reg[2][11:0];

    assign dac_drv_reg_ch1 = cfg_reg[3][11:0];
    assign dac_drv_reg_ch2 = cfg_reg[3][27:16];
    
    assign fr_rst_src_sel_ch1 = cfg_reg[4][0];
    assign fr_rst_src_sel_ch2 = cfg_reg[4][1];

    assign sync_fifo_write_ch1 = cfg_reg[5];
    assign sync_fifo_write_ch2 = cfg_reg[6];

    assign enc_bit_shift_x = cfg_reg[7][4:0];
    assign enc_bit_shift_z = cfg_reg[7][12:8];

endmodule
