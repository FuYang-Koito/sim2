module sampling_ctrl
(
    input clk,
    input rst_n,
    input srst,

    input enable,
    
    output reg vld_50Hz,
    output reg vld_1KHz,
    output reg vld_10KHz,
    output reg vld_20KHz,
    output reg vld_40KHz
);

    reg [20:0] cnt_50Hz;
    reg [17:0] cnt_1KHz;
    reg [13:0] cnt_10KHz;
    reg [12:0] cnt_20KHz;
    reg [11:0] cnt_40KHz;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_50Hz <= 1'b0;
            cnt_50Hz <= 21'd0;
        end
        else if (srst) begin
            vld_50Hz <= 1'b0;
            cnt_50Hz <= 21'd0;
        end
        else if (cnt_50Hz == 21'd1_999_999) begin
            vld_50Hz <= enable ? 1'b1 : 1'b0;
            cnt_50Hz <= 21'd0;
        end
        else begin
            vld_50Hz <= 1'b0;
            cnt_50Hz <= cnt_50Hz + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_1KHz <= 1'b0;
            cnt_1KHz <= 18'd0;
        end
        else if (srst) begin
            vld_1KHz <= 1'b0;
            cnt_1KHz <= 18'd0;
        end
        else if (cnt_1KHz == 18'd99999) begin
            vld_1KHz <= enable ? 1'b1 : 1'b0;
            cnt_1KHz <= 18'd0;
        end
        else begin
            vld_1KHz <= 1'b0;
            cnt_1KHz <= cnt_1KHz + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_10KHz <= 1'b0;
            cnt_10KHz <= 14'd0;
        end
        else if (srst) begin
            vld_10KHz <= 1'b0;
            cnt_10KHz <= 14'd0;
        end
        else if (cnt_10KHz == 14'd9999) begin
            vld_10KHz <= enable ? 1'b1 : 1'b0;
            cnt_10KHz <= 14'd0;
        end
        else begin
            vld_10KHz <= 1'b0;
            cnt_10KHz <= cnt_10KHz + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_20KHz <= 1'b0;
            cnt_20KHz <= 13'd0;
        end
        else if (srst) begin
            vld_20KHz <= 1'b0;
            cnt_20KHz <= 13'd0;
        end
        else if (cnt_20KHz == 13'd4999) begin
            vld_20KHz <= enable ? 1'b1 : 1'b0;
            cnt_20KHz <= 13'd0;
        end
        else begin
            vld_20KHz <= 1'b0;
            cnt_20KHz <= cnt_20KHz + 1'b1;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld_40KHz <= 1'b0;
            cnt_40KHz <= 12'd0;
        end
        else if (srst) begin
            vld_40KHz <= 1'b0;
            cnt_40KHz <= 12'd0;
        end
        else if (cnt_40KHz == 12'd2499) begin
            vld_40KHz <= enable ? 1'b1 : 1'b0;
            cnt_40KHz <= 12'd0;
        end
        else begin
            vld_40KHz <= 1'b0;
            cnt_40KHz <= cnt_40KHz + 1'b1;
        end
    end

endmodule
