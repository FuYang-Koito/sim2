module quad_conv 
#(parameter DWIDTH = 16)
(
    input [1:0] quadrant,

    input signed [DWIDTH-1:0] x_re_i,
    input signed [DWIDTH-1:0] x_im_i,

    output reg signed [DWIDTH-1:0] x_re_o,
    output reg signed [DWIDTH-1:0] x_im_o
);

    always @* begin
        case(quadrant)
            2'b00:  
                begin: first_quad
                    x_re_o = x_re_i;
                    x_im_o = x_im_i;
                end
            2'b01:  
                begin: second_quad
                    x_re_o = -x_im_i;
                    x_im_o = x_re_i;
                end
            2'b10:  
                begin: third_quad
                    x_re_o = -x_re_i;
                    x_im_o = -x_im_i;
                end
            2'b11:  
                begin: fourth_quad
                    x_re_o = x_im_i;
                    x_im_o = -x_re_i;
                end
        endcase
    end
    
endmodule
