module biquad_flt
#(parameter DWIDTH = 32, CW = 25, CW_F = 23, GW_F = 23)
(
    input logic clk,
    input logic rst_n,
    input logic srst,
    
    input logic [CW*4-1:0] coeff_i,

    input logic [DWIDTH-1:0] data_i,
    input logic vld_i,

    output logic signed [DWIDTH-1:0] data_o,
    output logic vld_o
);

    typedef enum logic [2:0] {IDLE   = 3'd0,
                              LOAD   = 3'd1, 
                              PROD1  = 3'd2,
                              PROD2  = 3'd3,
                              PROD3  = 3'd4,
                              PROD4  = 3'd5,
                              OUTPUT = 3'd6
                            } state_e;

    logic signed [CW-1:0] gain, b1, a1, a2;
    logic signed [DWIDTH-1:0] x1, x2, y1, y2;
    logic signed [DWIDTH-1:0] x1_nxt, x2_nxt, y1_nxt, y2_nxt;
    logic signed [DWIDTH+CW-1:0] prod1, prod2, prod3, prod4;
    logic signed [DWIDTH+CW-1:0] x2_sft;

    logic signed [DWIDTH-1:0] mult_a;
    logic signed [CW-1:0] mult_b;
    logic signed [DWIDTH+CW-1:0] prod_nxt;

    logic signed [DWIDTH+CW+3-1:0] accum_nxt;
    logic signed [DWIDTH+CW+3-1:0] accum;

    assign x2_sft = x2 <<< CW_F;

    assign accum_nxt = prod1 + prod2 + x2_sft - prod3 - prod4;

    assign prod_nxt = mult_a * mult_b;

    state_e state, next;

    assign gain = $signed(coeff_i[CW*4-1 -: CW]);
    assign b1   = $signed(coeff_i[CW*3-1 -: CW]);
    assign a1   = $signed(coeff_i[CW*2-1 -: CW]);
    assign a2   = $signed(coeff_i[CW*1-1 -: CW]);

    always_ff @(posedge clk, negedge rst_n)
        if (!rst_n) state <= IDLE;
        else if (srst) state <= IDLE;
        else        state <= next;

    always_comb begin
        next = IDLE;
        case(state)
            IDLE  :   next = vld_i ? LOAD : IDLE;
            LOAD  :   next = PROD1;
            PROD1 :   next = PROD2;
            PROD2 :   next = PROD3;
            PROD3 :   next = PROD4;
            PROD4 :   next = OUTPUT;
            OUTPUT:   next = IDLE;
        endcase
    end

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            mult_a <= '0;
            mult_b <= '0;
            x1 <= '0;
            x2 <= '0;
            y1 <= '0;
            y2 <= '0;
            prod1 <= '0;
            prod2 <= '0;
            prod3 <= '0;
            prod4 <= '0;
            accum <= '0;
            data_o <= '0;
            vld_o <= '0;
        end
        else if (srst) begin
            mult_a <= '0;
            mult_b <= '0;
            x1 <= '0;
            x2 <= '0;
            y1 <= '0;
            y2 <= '0;
            prod1 <= '0;
            prod2 <= '0;
            prod3 <= '0;
            prod4 <= '0;
            accum <= '0;
            data_o <= '0;
            vld_o <= '0;
        end
        else begin
            case(next)
                IDLE : 
                    begin
                        vld_o <= '0;
                    end
                LOAD:
                    begin
                        mult_a <= data_i;
                        mult_b <= gain;
                        accum <= (DWIDTH+CW+3)'(x2) <<< CW_F;
                    end
                PROD1: 
                    begin
                        mult_a <= x1;
                        mult_b <= b1;
                        x1 <= DWIDTH'(prod_nxt >>> GW_F);
                        x2 <= x1; 
                        prod1 <= prod_nxt;
                        accum <= accum + prod_nxt;
                    end
                PROD2:
                    begin
                        mult_a <= y1;
                        mult_b <= a1;
                        prod2 <= prod_nxt;
                        accum  <= accum + prod_nxt;
                    end
                PROD3:
                    begin
                        mult_a <= y2;
                        mult_b <= a2;
                        prod3 <= prod_nxt;
                        accum  <= accum - prod_nxt;
                    end
                PROD4:
                    begin
                        prod4 <= prod_nxt;
                        accum  <= accum - prod_nxt;
                        y2     <= y1;
                    end
                OUTPUT:
                    begin
                        y1     <= DWIDTH'(accum >>> CW_F);
                        data_o <= DWIDTH'(accum >>> CW_F);
                        vld_o  <= 1'b1;
                    end 
                default:
                    begin
                        mult_a <= '0;
                        mult_b <= '0;
                        x1     <= '0;
                        x2     <= '0;
                        y1     <= '0;
                        y2     <= '0;
                        prod1  <= '0;
                        prod2  <= '0;
                        prod3  <= '0;
                        prod4  <= '0;
                        accum  <= '0;
                        data_o <= '0;
                        vld_o  <= '0;
                    end
            endcase
        end
    end

endmodule
