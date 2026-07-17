// Update write buf through shuffle
// Mux Sel for output register occupied 10 bits
// mux_sel[9] == 1'b0: maintain its own value
// mux_sel[9] == 1'b1, mux_sel[8:6] select from {1'b1, 1'b0, comp_out, comp_r3, comp_r2, comp_r1, comp_r0, read_buf}

module out_buf_shuffle 
(
    input clk,
    input rst_n,
    input srst,

    // shuffle control
    input       shuffle_en,
    input [2:0] shuffle_slot,
//    input [9:0] shuffle_sel [0:8*64-1], 
    input [9:0] shuffle_sel [0:7][0:63],

    // shuffle data in
    input [63:0] read_buf,
    input [63:0] comp_r0,
    input [63:0] comp_r1,
    input [63:0] comp_r2,
    input [63:0] comp_r3,
    input [63:0] comp_rout,

    output reg [63:0] write_buf
);

    wire [5:0]  shuffle_64to1 [0:63];
    wire [63:0] shuffle_8to1;
    wire [63:0] shuffle_out;

    // register write_buf
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            write_buf <= 64'd0;
        else if (srst)
            write_buf <= 64'd0;
        else if (shuffle_en)
            write_buf <= shuffle_out;
    end

    // shuffle mux selection
    genvar i;
/*
    generate
        for(i = 0; i < 64; i = i + 1) begin: gen_write_buf_mux
            wire [8:0] sel_idx;
            assign sel_idx = (shuffle_slot << 6) + i;
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_0(read_buf,  shuffle_sel[sel_idx][5:0], shuffle_64to1[i][0]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_1(comp_r0,   shuffle_sel[sel_idx][5:0], shuffle_64to1[i][1]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_2(comp_r1,   shuffle_sel[sel_idx][5:0], shuffle_64to1[i][2]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_3(comp_r2,   shuffle_sel[sel_idx][5:0], shuffle_64to1[i][3]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_4(comp_r3,   shuffle_sel[sel_idx][5:0], shuffle_64to1[i][4]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_5(comp_rout, shuffle_sel[sel_idx][5:0], shuffle_64to1[i][5]);
            mux_Nto1 #(.DIN_WIDTH(8),  .SEL_WIDTH(3)) u_mux8   ({2'b10, shuffle_64to1[i]}, shuffle_sel[sel_idx][8:6], shuffle_8to1[i]);
            mux_Nto1 #(.DIN_WIDTH(2),  .SEL_WIDTH(1)) u_mux2   ({shuffle_8to1[i], write_buf[i]}, shuffle_sel[sel_idx][9], shuffle_out[i]);

        end
    endgenerate
*/
    generate
        for(i = 0; i < 64; i = i + 1) begin: gen_write_buf_mux
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_0(read_buf,  shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][0]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_1(comp_r0,   shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][1]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_2(comp_r1,   shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][2]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_3(comp_r2,   shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][3]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_4(comp_r3,   shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][4]);
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_5(comp_rout, shuffle_sel[shuffle_slot][i][5:0], shuffle_64to1[i][5]);
            mux_Nto1 #(.DIN_WIDTH(8),  .SEL_WIDTH(3)) u_mux8   ({2'b10, shuffle_64to1[i]}, shuffle_sel[shuffle_slot][i][8:6], shuffle_8to1[i]);
            mux_Nto1 #(.DIN_WIDTH(2),  .SEL_WIDTH(1)) u_mux2   ({shuffle_8to1[i], write_buf[i]}, shuffle_sel[shuffle_slot][i][9], shuffle_out[i]);

        end
    endgenerate
endmodule
