module nco
#(parameter DWIDTH = 16, PHASE_W = 20)
(
    input clk,
    input rst_n,
    input srst,

    input [1:0] smpl_rate_sel, //0 - 10KHz, 1 - 20KHz, 2 - 40KHz

    input signed [28:0] freq_offset,
    output reg signed [PHASE_W-1:0] phi_reg,

    input [7:0] base_freq,
    input vld_i,

    output wire [DWIDTH-1:0] d_re_o,
    output wire [DWIDTH-1:0] d_im_o
);

    wire signed [30:0] phi_nxt;
    reg phi_vld;

    wire [29:0] base_freq_sft;
    wire signed [30:0] target_freq;

    wire [DWIDTH-1:0] d_re, d_im;
    wire [DWIDTH-1:0] d_re_nxt, d_im_nxt;
    wire d_vld_wire;

    assign base_freq_sft = base_freq << PHASE_W;
    assign target_freq = $signed(base_freq_sft) + freq_offset;
    assign phi_nxt = (target_freq / 'sd10000) >>> smpl_rate_sel; //Avoiding the inferral of a divider

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phi_reg <= {PHASE_W{1'b0}};
            phi_vld <= 1'b0;
        end
        else if (srst) begin
            phi_reg <= {PHASE_W{1'b0}};
            phi_vld <= 1'b0;
        end
        else if (vld_i) begin
            phi_reg <= phi_reg + phi_nxt;
            phi_vld <= 1'b1;
        end
        else
            phi_vld <= 1'b0;
    end

    cordic_p2r_pipeline #(
        .DWIDTH (DWIDTH),
        .STG (15),
        .PHASE_W (PHASE_W)
    ) u_cordic_p2r (
        .clk    (clk),
        .rst_n  (rst_n),
        .srst   (srst),
        
        .x_re_i (16'h7FFF),
        .x_im_i (16'h0000),
        .x_vld_i (phi_vld),

        .phase_i (phi_reg),

        .x_re_o (d_re_o),
        .x_im_o (d_im_o),
        .x_vld_o ()
    );

endmodule
