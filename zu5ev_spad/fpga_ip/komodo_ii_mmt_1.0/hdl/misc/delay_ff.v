module delay_ff
#(parameter DWIDTH = 16)
(
    input clk,
    input rst_n,
    input srst,

    input [DWIDTH-1:0] data_i,
    input vld_i,
    input [3:0] delay_sel,

    output reg [DWIDTH-1:0] data_o
);

    reg [DWIDTH-1:0] data_reg0;
    reg [DWIDTH-1:0] data_reg1;
    reg [DWIDTH-1:0] data_reg2;
    reg [DWIDTH-1:0] data_reg3;
    reg [DWIDTH-1:0] data_reg4;
    reg [DWIDTH-1:0] data_reg5;
    reg [DWIDTH-1:0] data_reg6;
    reg [DWIDTH-1:0] data_reg7;
    reg [DWIDTH-1:0] data_reg8;
    reg [DWIDTH-1:0] data_reg9;
    reg [DWIDTH-1:0] data_reg10;
    reg [DWIDTH-1:0] data_reg11;
    reg [DWIDTH-1:0] data_reg12;
    reg [DWIDTH-1:0] data_reg13;
    reg [DWIDTH-1:0] data_reg14;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_reg0 <= {DWIDTH{1'b0}};
            data_reg1 <= {DWIDTH{1'b0}};
            data_reg2 <= {DWIDTH{1'b0}};
            data_reg3 <= {DWIDTH{1'b0}};
            data_reg4 <= {DWIDTH{1'b0}};
            data_reg5 <= {DWIDTH{1'b0}};
            data_reg6 <= {DWIDTH{1'b0}};
            data_reg7 <= {DWIDTH{1'b0}};
            data_reg8 <= {DWIDTH{1'b0}};
            data_reg9 <= {DWIDTH{1'b0}};
            data_reg10 <= {DWIDTH{1'b0}};
            data_reg11 <= {DWIDTH{1'b0}};
            data_reg12 <= {DWIDTH{1'b0}};
            data_reg13 <= {DWIDTH{1'b0}};
            data_reg14 <= {DWIDTH{1'b0}};
        end
        else if (srst) begin
            data_reg0 <= {DWIDTH{1'b0}};
            data_reg1 <= {DWIDTH{1'b0}};
            data_reg2 <= {DWIDTH{1'b0}};
            data_reg3 <= {DWIDTH{1'b0}};
            data_reg4 <= {DWIDTH{1'b0}};
            data_reg5 <= {DWIDTH{1'b0}};
            data_reg6 <= {DWIDTH{1'b0}};
            data_reg7 <= {DWIDTH{1'b0}};
            data_reg8 <= {DWIDTH{1'b0}};
            data_reg9 <= {DWIDTH{1'b0}};
            data_reg10 <= {DWIDTH{1'b0}};
            data_reg11 <= {DWIDTH{1'b0}};
            data_reg12 <= {DWIDTH{1'b0}};
            data_reg13 <= {DWIDTH{1'b0}};
            data_reg14 <= {DWIDTH{1'b0}};
        end
        else if (vld_i) begin
            data_reg0  <= data_i;
            data_reg1  <= data_reg0;
            data_reg2  <= data_reg1;
            data_reg3  <= data_reg2;
            data_reg4  <= data_reg3;
            data_reg5  <= data_reg4;
            data_reg6  <= data_reg5;
            data_reg7  <= data_reg6;
            data_reg8  <= data_reg7;
            data_reg9  <= data_reg8;
            data_reg10 <= data_reg9;
            data_reg11 <= data_reg10;
            data_reg12 <= data_reg11;
            data_reg13 <= data_reg12;
            data_reg14 <= data_reg13;
        end
        else begin
            data_reg0  <= data_reg0; 
            data_reg1  <= data_reg1; 
            data_reg2  <= data_reg2; 
            data_reg3  <= data_reg3; 
            data_reg4  <= data_reg4; 
            data_reg5  <= data_reg5; 
            data_reg6  <= data_reg6; 
            data_reg7  <= data_reg7; 
            data_reg8  <= data_reg8; 
            data_reg9  <= data_reg9; 
            data_reg10 <= data_reg10;
            data_reg11 <= data_reg11;
            data_reg12 <= data_reg12;
            data_reg13 <= data_reg13;
            data_reg14 <= data_reg14;
        end
    end

    always @* begin
        case (delay_sel)
            4'd0: data_o  <= data_i;
            4'd1: data_o  <= data_reg0;
            4'd2: data_o  <= data_reg1;
            4'd3: data_o  <= data_reg2;
            4'd4: data_o  <= data_reg3;
            4'd5: data_o  <= data_reg4;
            4'd6: data_o  <= data_reg5;
            4'd7: data_o  <= data_reg6;
            4'd8: data_o  <= data_reg7;
            4'd9: data_o  <= data_reg8;
            4'd10: data_o <= data_reg9;
            4'd11: data_o <= data_reg10;
            4'd12: data_o <= data_reg11;
            4'd13: data_o <= data_reg12;
            4'd14: data_o <= data_reg13;
            4'd15: data_o <= data_reg14;
            default: data_o <= data_o;
        endcase
    end

endmodule
