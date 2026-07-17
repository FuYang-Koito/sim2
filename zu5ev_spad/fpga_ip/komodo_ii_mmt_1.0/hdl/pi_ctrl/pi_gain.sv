module pi_gain
(
    input logic clk,
    input logic rst_n,
    input logic srst,

    input logic [15:0] kp_cfg,
    input logic [17:0] ki_cfg,
    input logic [17:0] kb_cfg,
    input logic signed [15:0] max_output_cfg,
    input logic signed [15:0] min_output_cfg,

    input logic signed [15:0] ampError,
    input logic err_vld_i,

    output logic signed [15:0] ampOut
);

    logic        [21:0] kp;
    logic signed [31:0] maxout;
    logic signed [31:0] minout;

    logic signed [38:0] prop;
    logic signed [34:0] scale;
    logic signed [48:0] bk;

    logic signed [49:0] integral;  //Check bit-width
    logic signed [31:0] integral_nxt;
    logic signed [31:0] integral_reg;

    logic signed [39:0] result;  //Check bit-width
    logic signed [31:0] result_nxt;
    logic signed [15:0] result_reg;

    logic signed [31:0] sat_lvl_nxt;
    logic signed [31:0] sat_lvl_reg;

    assign kp = kp_cfg * 6'd50;
    assign maxout = max_output_cfg * 7'sd50 <<< 8;
    assign minout = min_output_cfg * 7'sd50 <<< 8;

    assign prop = ampError * $signed(23'(kp));
    assign scale = ampError * $signed(19'(ki_cfg));
    assign bk = sat_lvl_reg * $signed(19'(kb_cfg));

    assign integral = integral_reg + scale + bk;

    assign result = prop + integral_nxt;

    assign ampOut = result_reg;

    always_comb
        if (integral > maxout)
            integral_nxt = maxout;
        else if (integral < minout)
            integral_nxt = minout;
        else
            integral_nxt = 32'(integral);

    always_comb begin
        if (result > maxout) begin
            result_nxt = maxout;
            sat_lvl_nxt = maxout - result;
        end
        else if (result < minout) begin
            result_nxt = minout;
            sat_lvl_nxt = minout - result;
        end
        else begin
            result_nxt = 32'(result);
            sat_lvl_nxt = 32'd0;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            integral_reg <= 32'b0;
            sat_lvl_reg <= 32'b0;
            result_reg <= 16'b0; 
        end
        else if (srst) begin
            integral_reg <= 32'b0;
            sat_lvl_reg <= 32'b0;
            result_reg <= 16'b0; 
        end
        else if (err_vld_i) begin
            integral_reg <= integral_nxt;
            sat_lvl_reg <= sat_lvl_nxt;
            result_reg <= 16'((35'(result_nxt) * 7'd41) >>> 19);
        end
        else begin
            integral_reg <= integral_reg;
            sat_lvl_reg <= sat_lvl_reg;
            result_reg <= result_reg;
        end
    end
            
endmodule
