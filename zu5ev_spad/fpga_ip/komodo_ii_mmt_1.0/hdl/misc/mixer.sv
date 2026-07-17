module mixer
#(parameter DWIDTH = 16, RESULT_SFT = 15)
(
    input clk,
    input rst_n,
    input srst,

    input signed [DWIDTH-1:0] i_re_a,

    input signed [DWIDTH-1:0] i_re_b,
    input signed [DWIDTH-1:0] i_im_b,

    output logic signed [DWIDTH-1:0] o_re,
    output logic signed [DWIDTH-1:0] o_im
);

    logic signed [DWIDTH*2-1:0] o_re_nxt, o_im_nxt;

    assign o_re_nxt = (i_re_a * i_re_b) >>> RESULT_SFT;
    assign o_im_nxt = (i_re_a * i_im_b) >>> RESULT_SFT;

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            o_re <= '0;
            o_im <= '0;
        end
        else if (srst) begin
            o_re <= '0;
            o_im <= '0;
        end
        else begin
            o_re <= DWIDTH'(o_re_nxt);
            o_im <= DWIDTH'(o_im_nxt);
        end
    end

endmodule
