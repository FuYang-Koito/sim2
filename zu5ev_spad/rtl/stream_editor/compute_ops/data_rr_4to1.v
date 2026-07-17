
module data_rr_4to1 #(
    parameter DATA_WIDTH = 32
)
(
    input  clk,
    input  rstn,

    // Input Data
    output in_0_ready,
    input  in_0_valid,
    input  [DATA_WIDTH-1:0] in_0_data,

    output in_1_ready,
    input  in_1_valid,
    input  [DATA_WIDTH-1:0] in_1_data,

    output in_2_ready,
    input  in_2_valid,
    input  [DATA_WIDTH-1:0] in_2_data,

    output in_3_ready,
    input  in_3_valid,
    input  [DATA_WIDTH-1:0] in_3_data,

    // Output data
    input  out_ready,
    output reg out_valid,
    output reg [DATA_WIDTH-1:0] out_data
);

    wire enable;
    wire [3:0] req;
    wire [3:0] grant;
    reg  data_complete;

    always @(posedge clk, negedge rstn) begin
        if (~rstn) begin
            data_complete <= 1'b1;
        end 
        else begin
            if (out_ready && out_valid) begin
                data_complete <= 1'b1;
            end
            else if(|req) begin
                data_complete <= 1'b0;
            end
        end
    end

    assign req = {in_3_valid, in_2_valid, in_1_valid, in_0_valid};
    assign enable = data_complete && (in_3_valid | in_2_valid | in_1_valid | in_0_valid);

    // Round-robin Arbitration
    rr_arb #(
        .NUM_OF_CHNLS(4)
    ) u_rr_arb (
        .rstn(rstn),
        .clk(clk),
        .enable(enable),
        .req(req),
        .grant(grant)
    );

    // Data 4-to-1 Mux
    assign in_0_ready = out_ready && grant[0];
    assign in_1_ready = out_ready && grant[1];
    assign in_2_ready = out_ready && grant[2];
    assign in_3_ready = out_ready && grant[3];

    always@(*) begin
        case(grant)
            4'b0001: 
                begin
                    out_data = in_0_data;
                    out_valid = in_0_valid;
                end
            4'b0010: 
                begin
                    out_data = in_1_data;
                    out_valid = in_1_valid;
                end
            4'b0100: 
                begin
                    out_data = in_2_data;
                    out_valid = in_2_valid;
                end
            4'b1000: 
                begin
                    out_data = in_3_data;
                    out_valid = in_3_valid;
                end
            default: 
                begin
                    out_data = 0;
                    out_valid = 1'b0;
                end
        endcase
    end

endmodule
