module nco_mixer
#(parameter DWIDTH = 16, RESULT_SFT = 14)
(
    input clk,
    input rst_n,
    input srst,

    input [2:0] padding,

    input signed [DWIDTH-1:0] i_re_a,

    input signed [DWIDTH-1:0] i_re_b,
    input signed [DWIDTH-1:0] i_im_b,

    output reg signed [DWIDTH-1:0] o_re,
    output reg signed [DWIDTH-1:0] o_im
);
    
    wire signed [DWIDTH*2-1:0] o_re_nxt, o_im_nxt;
    reg signed [DWIDTH-1:0] o_re_sat, o_im_sat;

    assign o_re_nxt = (i_re_a * i_re_b) >>> (RESULT_SFT - padding);
    assign o_im_nxt = (i_re_a * i_im_b) >>> (RESULT_SFT - padding);

    always@(*) begin
        if(o_re_nxt >= 32'sd32767)
            o_re_sat = 16'h7FFF;
        else if(o_re_nxt <= -32'sd32768)
            o_re_sat = 16'h8000;
        else
            o_re_sat = o_re_nxt[DWIDTH-1:0];
    end
   
    always@(*) begin
        if(o_im_nxt >= 32'sd32767)
            o_im_sat = 16'h7FFF;
        else if(o_im_nxt <= -32'sd32768)
            o_im_sat = 16'h8000;
        else
            o_im_sat = o_im_nxt[DWIDTH-1:0];
    end 
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            o_re <= {DWIDTH{1'b0}};
            o_im <= {DWIDTH{1'b0}};
        end
        else if (srst) begin
            o_re <= {DWIDTH{1'b0}};
            o_im <= {DWIDTH{1'b0}};
        end
        else begin
            o_re <= o_re_sat;
            o_im <= o_im_sat;
        end
    end

endmodule
