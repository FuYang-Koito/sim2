// Round-Robin Arbiter

module rr_arb #(
    parameter NUM_OF_CHNLS = 4
)
(
    input rstn,
    input clk,

    input enable,
    input [NUM_OF_CHNLS-1:0] req,
    output reg [NUM_OF_CHNLS-1:0] grant 
);

    reg [NUM_OF_CHNLS-1:0] req_r;
    reg [NUM_OF_CHNLS-1:0] priority_pos; // one-hot to indicate current priority channel

    // req/grant extension to find out the first 1 after the priority channel
    reg [2*NUM_OF_CHNLS-1:0] double_req;
    reg [2*NUM_OF_CHNLS-1:0] double_grant;

    wire grant_valid;

    // Register req when arbiter enable
    // Shift priority position when enable
    always @(posedge clk, negedge rstn) begin
        if (~rstn) begin
            req_r <= 0;
            priority_pos <= {{NUM_OF_CHNLS-1{1'b0}}, 1'b1};
        end
        else begin
            if (enable) begin
                req_r <= req;
                if ((|req) && grant_valid) begin
                    priority_pos <= {grant[NUM_OF_CHNLS-2:0], grant[NUM_OF_CHNLS-1]};
                end
            end
        end
    end

    // grant channel calculation
    always @(*) begin
        double_req = {req_r, req_r};
        double_grant = double_req & (~(double_req - priority_pos));
        grant = double_grant[2*NUM_OF_CHNLS-1:NUM_OF_CHNLS] | double_grant[NUM_OF_CHNLS-1:0];
    end

    assign grant_valid = (|grant);

endmodule
