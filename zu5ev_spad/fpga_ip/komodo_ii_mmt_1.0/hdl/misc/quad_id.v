module quad_id 
#(parameter PHASE_W = 20)
(
    input clk,
    input rst_n,
    input srst,

    input signed [PHASE_W-1:0] phase_x,
    input signed [PHASE_W-1:0] phase_z,

    output reg [1:0] quad_id
);

    wire signed [PHASE_W-1:0] diff;

    assign diff = phase_x - phase_z;

    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            quad_id <= 2'b00;
        else if (srst)
            quad_id <= 2'b00;
        else 
            quad_id <= diff[PHASE_W-1 -: 2];

endmodule 
