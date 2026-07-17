module vld_gen
#(
    parameter SYS_CLK = 100000000,
    parameter SMPL_RATE = 5000
)
(
    input  logic clk,
    input  logic rst_n,
    input  logic srst,

    input  logic enb,
    input  logic [1:0] smpl_rate_sel,
    output logic vld_o
);

    localparam SMPL_CNT = SYS_CLK / SMPL_RATE;
    localparam CNTR_WIDTH = $clog2(SMPL_CNT);

    reg [CNTR_WIDTH-1:0] cnt;

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            cnt <= '0;
            vld_o <= 1'b0;
        end
        else if (srst) begin
            cnt <= '0;
            vld_o <= 1'b0;
        end
        else if (cnt == (SMPL_CNT >> smpl_rate_sel) - 1'b1) begin
            cnt <= '0;
            vld_o <= enb;
        end
        else begin
            cnt <= cnt + 1'b1;
            vld_o <= 1'b0;
        end
    end

endmodule
