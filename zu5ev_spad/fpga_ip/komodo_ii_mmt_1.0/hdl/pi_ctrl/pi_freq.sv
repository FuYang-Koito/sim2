module pi_freq
(
    input logic clk,
    input logic rst_n,
    input logic srst,

    input logic [15:0] kp_cfg,
    input logic [17:0] ki_cfg,
    //kb = 0
    input logic [7:0] max_output_cfg,

    input logic signed [19:0] phaseError,
    input logic err_vld_i,

    output logic signed [31:0] freqOut
);

    logic        [21:0] kp;
    logic signed [39:0] maxout;
    logic signed [39:0] minout;

    logic signed [42:0] prop;
    logic signed [38:0] scale;

    logic signed [40:0] integral;
    logic signed [39:0] integral_nxt;
    logic signed [39:0] integral_reg;

    logic signed [43:0] result;
    logic signed [39:0] result_nxt;
    logic signed [39:0] result_reg;

    assign kp = kp_cfg * 6'd50;
    assign maxout = $signed(9'(max_output_cfg)) * 7'sd50 * 19'sh28be6 <<< 8;
    assign minout = -maxout;

    assign prop = phaseError * $signed(23'(kp));
    assign scale = phaseError * $signed(19'(ki_cfg));

    assign integral = integral_reg + scale;

    assign freqOut = 32'(result_reg);
    assign result = prop + integral_nxt;

    always_comb
        if (integral > maxout)
            integral_nxt = maxout;
        else if (integral < minout)
            integral_nxt = minout;
        else
            integral_nxt = 40'(integral);

    always_comb
        if (result > maxout)
            result_nxt = maxout;
        else if (result < minout)
            result_nxt = minout;
        else 
            result_nxt = 40'(result);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            integral_reg <= 40'b0;
            result_reg <= 40'b0; 
        end
        else if (srst) begin
            integral_reg <= 40'b0;
            result_reg <= 40'b0; 
        end
        else if (err_vld_i) begin
            integral_reg <= integral_nxt;
            result_reg <= 40'((53'(result_nxt) * 13'sd2059) >>> 22);
        end
        else begin
            integral_reg <= integral_reg;
            result_reg <= result_reg;
        end
    end
            
endmodule
