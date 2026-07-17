module nco_signal_gen
#(parameter DWIDTH = 16, BASE_SAMPLE_FREQ = 'sd5000)
(
    input clk,
    input rst_n,
    input srst,

    input [1:0] smpl_rate_sel,
    input [11:0] base_freq,
    input [19:0] freq_offset, // 0 - 1Hz
    input vld_i,

    output logic [DWIDTH-1:0] d_re_o,
    output logic [DWIDTH-1:0] d_im_o
);
    logic signed [19:0] phi_nxt;
    logic signed [19:0] phi_reg;
    logic phi_vld;

    logic signed [31:0] target_freq;

    assign target_freq = {base_freq,freq_offset};
    assign phi_nxt = 20'((target_freq / BASE_SAMPLE_FREQ) >>> smpl_rate_sel); //Avoiding the inferral of a divider

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            phi_reg <= '0;
            phi_vld <= '0;
        end
        else if (srst) begin
            phi_reg <= '0;
            phi_vld <= '0;
        end
        else if (vld_i) begin
            phi_reg <= 20'(phi_reg + phi_nxt);
            phi_vld <= 1'b1;
        end
        else
            phi_vld <= 1'b0;
    end

    cordic_p2r_pipeline #(
        .DWIDTH (DWIDTH),
        .STG (15),
        .PHASE_W (20)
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
