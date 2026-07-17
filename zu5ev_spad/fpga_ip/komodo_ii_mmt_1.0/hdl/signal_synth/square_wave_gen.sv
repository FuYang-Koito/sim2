module square_wave_gen
(
    input  logic clk,
    input  logic rst_n,
    input  logic [15:0] d_max,
    input  logic [15:0] d_min,

    input  logic [31:0] period,
    input  logic [31:0] offset,

    output logic [15:0] wave_o
);

    logic [31:0] half_period;
    assign half_period = period >> 1;

    logic [31:0] cnt;

    always_ff @(posedge clk, negedge rst_n)
        if (!rst_n)
            cnt <= '0;
        else if (cnt == period - 1'b1)
            cnt <= '0;
        else
            cnt <= cnt + 1'b1;

    always_ff @(posedge clk, negedge rst_n)
        if (!rst_n) 
            wave_o <= '0;
        else 
            wave_o <= (cnt >= offset && cnt <= offset + half_period) ? d_max : d_min;

endmodule
