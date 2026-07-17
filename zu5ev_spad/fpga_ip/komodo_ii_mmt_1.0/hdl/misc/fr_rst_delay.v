module fr_rst_delay
#(parameter DWIDTH = 16)
(
    input clk,
    input rst_n,
    input srst,
    
    input [DWIDTH-1:0] x_data_i,
    input [DWIDTH-1:0] z_data_i,
    input vld_i,
    input [1:0] delay_sel,

    output [DWIDTH-1:0] x_data_o,
    output [DWIDTH-1:0] z_data_o
);

    delay_ff #(
        .DWIDTH (DWIDTH)
    ) u_x_delay (
        .clk (clk),
        .rst_n (rst_n),
        .srst (srst),
        .data_i (x_data_i),
        .vld_i (vld_i),
        .delay_sel (delay_sel),
        .data_o (x_data_o)
    );

    delay_ff #(
        .DWIDTH (DWIDTH)
    ) u_z_delay (
        .clk (clk),
        .rst_n (rst_n),
        .srst (srst),
        .data_i (z_data_i),
        .vld_i (vld_i),
        .delay_sel (delay_sel),
        .data_o (z_data_o)
    );

endmodule
        
