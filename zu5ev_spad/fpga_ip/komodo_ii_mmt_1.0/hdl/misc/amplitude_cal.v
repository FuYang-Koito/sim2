module amplitude_cal
#(parameter DWIDTH = 16, SAMPLE_BIT_W = 10)
(
    input clk,
    input rst_n,
    input srst,

    input signed [DWIDTH-1:0] data_i,
    input vld_i,

    output reg [DWIDTH*2-1:0] ampMeanSquare
);

    //localparam SAMPLE_BIT_W = $bits(SAMPLE_SIZE);
    localparam SAMPLE_SIZE = 2 ** SAMPLE_BIT_W;

    reg [SAMPLE_BIT_W-1:0] sample_cnt;
    wire [DWIDTH*2-1:0] data_squared;
    reg [(DWIDTH*2+SAMPLE_BIT_W-1):0] data_squared_sum;
    wire [DWIDTH*2-1:0] ampMeanSquare_nxt;
    wire update_rdy;

    assign data_squared = data_i * data_i;
    assign update_rdy = (sample_cnt == (SAMPLE_SIZE - 1'b1));
    assign ampMeanSquare_nxt = data_squared_sum >> SAMPLE_BIT_W;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_cnt <= {SAMPLE_BIT_W{1'b0}};
            data_squared_sum <= {(DWIDTH*2+SAMPLE_BIT_W){1'b0}};
            ampMeanSquare <= {(DWIDTH*2){1'b0}};
        end
        else if (srst) begin
            sample_cnt <= {SAMPLE_BIT_W{1'b0}};
            data_squared_sum <= {(DWIDTH*2+SAMPLE_BIT_W){1'b0}};
            ampMeanSquare <= {(DWIDTH*2){1'b0}};
        end
        else if (vld_i) begin
            data_squared_sum <= data_squared_sum + $unsigned(data_squared);
            sample_cnt <= sample_cnt + 1'b1;
        end
        else if (update_rdy) begin
            sample_cnt <= {SAMPLE_BIT_W{1'b0}};
            data_squared_sum <= {(DWIDTH*2+SAMPLE_BIT_W){1'b0}};
            ampMeanSquare <= ampMeanSquare_nxt;
        end
        else begin
            sample_cnt <= sample_cnt;
            data_squared_sum <= data_squared_sum;
            ampMeanSquare <= ampMeanSquare;
        end
    end

endmodule
