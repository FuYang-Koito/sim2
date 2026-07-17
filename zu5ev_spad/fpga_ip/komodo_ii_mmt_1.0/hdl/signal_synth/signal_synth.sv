module signal_synth
#(
    parameter DWIDTH = 16, 
    parameter BASE_SAMPLE_FREQ = 'sd5000,
    parameter NCO_CNT = 6
)
(
    input logic clk,
    input logic rst_n,
    input logic srst,

    input logic [1:0] smpl_rate_sel,
    input logic vld_i,

    input logic        [31:0] nco_freq [0:NCO_CNT-1],
    input logic signed [19:0] phase_shift [0:NCO_CNT-1],
    input logic signed [15:0] freq_scale [0:NCO_CNT-1],
    input logic signed [15:0] output_scale,

    output logic signed [DWIDTH-1:0] d_im_o
);

    localparam WIDTH_NCO_CNT = $clog2(NCO_CNT);
    localparam NCO_CNT_CAST = WIDTH_NCO_CNT'(NCO_CNT);

    typedef enum logic [1:0]
    {
        IDLE = 2'd0,
        FREQ_SCALE = 2'd1,
        OUT_SCALE = 2'd2
    } state_e;

    state_e curr_state, next_state;

    logic signed [DWIDTH-1:0] d_im_o_nxt;

    logic signed [DWIDTH-1:0] nco_re_o [0:NCO_CNT-1];
    logic signed [DWIDTH-1:0] nco_im_o [0:NCO_CNT-1];

    logic signed [DWIDTH-1:0] nco_re_shifted [0:NCO_CNT-1];
    logic signed [DWIDTH-1:0] nco_im_shifted [0:NCO_CNT-1];

    logic signed [DWIDTH-1:0] scale_prod_nxt;
    logic signed [DWIDTH+WIDTH_NCO_CNT-1:0] accum_nxt, accum;

    logic freq_scale_done;
    logic [WIDTH_NCO_CNT-1:0] iter_nxt, iter;

    logic signed [15:0] scale_nxt;
    logic signed [DWIDTH+WIDTH_NCO_CNT-1:0] signal_nxt;

    assign scale_prod_nxt = DWIDTH'((scale_nxt * (DWIDTH*2+WIDTH_NCO_CNT)'(signal_nxt)) >>> 15);
    assign freq_scale_done = iter == NCO_CNT_CAST;

    always_ff @(posedge clk, negedge rst_n) 
        if (!rst_n)
            curr_state <= IDLE;
        else if (srst)
            curr_state <= IDLE;
        else 
            curr_state <= next_state;

    always_comb begin
        next_state = IDLE;
        case (curr_state)
            IDLE:
                next_state = vld_i ? FREQ_SCALE : IDLE;
            FREQ_SCALE:
                next_state = freq_scale_done ? OUT_SCALE : FREQ_SCALE;
            OUT_SCALE:
                next_state = IDLE;
            default:
                next_state = IDLE;
        endcase
    end

    always_comb begin
        iter_nxt = '0;
        scale_nxt = '0;
        signal_nxt = '0;
        accum_nxt = accum;
        d_im_o_nxt = d_im_o;
        if (next_state == FREQ_SCALE) begin
            iter_nxt = iter + 1'b1;
            scale_nxt = freq_scale[iter];
            signal_nxt = (DWIDTH+WIDTH_NCO_CNT)'(nco_im_shifted[iter]);
            accum_nxt = accum + scale_prod_nxt;
        end
        else if (next_state == OUT_SCALE) begin
            scale_nxt = output_scale;
            signal_nxt = accum;
            d_im_o_nxt = DWIDTH'(scale_prod_nxt);
        end
        else if (curr_state == OUT_SCALE && next_state == IDLE) begin
            accum_nxt = '0;
        end
    end

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            iter <= '0;
            accum <= '0;
            d_im_o <= '0;
        end
        else if (srst) begin
            iter <= '0;
            accum <= '0;
            d_im_o <= '0;
        end
        else begin
            iter <= iter_nxt;
            accum <= accum_nxt;
            d_im_o <= d_im_o_nxt;
        end
    end

    genvar i;

    generate
        for (i = 0; i < NCO_CNT; i++) begin: nco_array_gen

            nco_signal_gen #(
                .DWIDTH (DWIDTH),
                .BASE_SAMPLE_FREQ (BASE_SAMPLE_FREQ)
            ) u_nco_array (
                .clk           (clk),
                .rst_n         (rst_n),
                .srst          (srst),
                .smpl_rate_sel (smpl_rate_sel),
                .base_freq     (nco_freq[i][31:20]),
                .freq_offset   (nco_freq[i][19:0]),
                .vld_i         (vld_i),
                .d_re_o        (nco_re_o[i]),
                .d_im_o        (nco_im_o[i])
            );

            cordic_p2r_pipeline #(
                .DWIDTH (DWIDTH),
                .STG (15)
            ) u_phase_shift (
                .clk     (clk),
                .rst_n   (rst_n),
                .srst    (srst),
                .x_re_i  (nco_re_o[i]),
                .x_im_i  (nco_im_o[i]),
                .x_vld_i (vld_i),
                .phase_i (phase_shift[i]),
                .x_re_o  (nco_re_shifted[i]),
                .x_im_o  (nco_im_shifted[i]),
                .x_vld_o ()
            );

        end
    endgenerate

endmodule
