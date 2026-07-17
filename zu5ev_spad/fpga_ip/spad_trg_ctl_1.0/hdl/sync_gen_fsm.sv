// `timescale 1 ns / 1 ps

module sync_gen_fsm
(
    input  logic               clk,  //100MHz; 10ns
    input  logic               rst_n,

    input  logic               sync_gen_enb,
    input  logic               sw_f_sync,
    input  logic               enc_pos_chk,
    input  logic               dir_invert,

    input  logic               i_comrdy,
    input  logic signed [31:0] i_enc,
    input  logic               i_direction,

    input  logic [15:0]        enc_inc,
    input  logic signed [31:0] enc_lower_boundary,
    input  logic signed [31:0] enc_upper_boundary,

    input  logic [15:0]        roi_enc_inc,
    input  logic signed [31:0] roi_enc_lb,
    input  logic signed [31:0] roi_enc_ub,
    input  logic signed [31:0] roi_enc_span,

    input  logic               roi_enable,

    output logic [7:0]         lut_idx,
    input  logic [31:0]        lut_rdata,

    input  logic [4:0]         prob_trig_count,

    output logic               o_enc_push,

    output logic               o_f_sync,
    output logic               o_s_sync,
    output logic               o_trg,
    output logic               o_pst_trg,
    output logic [3:0]         o_sel,
    output logic [11:0]        o_fireid,
    output logic [13:0]        o_ssync_cnt
);

    localparam IDX_F_START  = 8'd0;
    localparam IDX_S_START  = 8'd1;
    localparam IDX_TRG      = 8'd2;
    localparam IDX_PSTG     = 8'd42;
    localparam IDX_SS_RSTRT = 8'd43;
    localparam IDX_S_END    = 8'd44;
    localparam IDX_F_END    = 8'd45;

    localparam TMR_CNT_W = 20;
    localparam N_SS_W = 14;

    typedef enum logic [3:0]
    {
        IDLE     = 4'd0,
        F_START  = 4'd1,
        S_START  = 4'd2,
        TRIG     = 4'd3,
        PSTRG    = 4'd4,
        SS_RSTRT = 4'd5,
        S_END    = 4'd6,
        F_END    = 4'd7,
        SW_FSYNC = 4'd8,
        SS_LOW = 4'd9,
        SS_RSTRT_NOWAIT = 4'd10
    } state_e;

    state_e curr_state;

    logic [TMR_CNT_W-1:0] cnt_timer;
    logic [13:0] ss_cnt;
    logic [13:0] ssync_cnt;

    logic [11:0] t_ssyns;
    logic [11:0] t_trgs;
    logic [13:0] n_ss;
    logic [5:0]  n_trg;
    logic [11:0] t_trg;
    logic [7:0]  t_trgh;
    logic [6:0]  trg_offset;
    logic [6:0]  t_ptrgs;
    logic [11:0] t_ptrge;
    logic [7:0]  t_ptrgh;
    logic [11:0] t_ptrg;
    logic [19:0] t_ssynl;
    logic [11:0] t_ssyne;
    logic [19:0] t_fsynl;

    logic f_sync;
    logic s_sync;
    logic trg;
    logic pst_trg;
    logic enc_push;
    logic main_ssync;
    logic [3:0] sel;

    logic [13:0] skip_n_ssync;
    logic signed [31:0] enc_temp;
    logic signed [31:0] roi_enc_dir0_low_bound, roi_enc_dir0_up_bound;
    logic signed [31:0] roi_enc_dir1_low_bound, roi_enc_dir1_up_bound;

    logic [31:0] lut_temp0, lut_temp1;

    logic enc_anchor_reached;
    logic enc_orig_reached;
    logic enc_in_roi, dir0_in_roi, dir1_in_roi;
    logic [15:0] enc_inc_int;

    logic direction;
    logic direction_temp;
    logic direction_changed;

    assign o_f_sync = f_sync;
    assign o_s_sync = s_sync;
    assign o_pst_trg = pst_trg;
    assign o_trg = trg;
    assign o_sel = sel;
    assign o_enc_push = enc_push;
    assign o_fireid = ssync_cnt[11:0];
    assign o_ssync_cnt = ssync_cnt;

    assign direction = dir_invert ? ~i_direction : i_direction;
    assign enc_anchor_reached = abs(i_enc - enc_temp) >= 32'(enc_inc_int);
    assign direction_changed = direction_temp ^ direction;

    // ssync sequence: [probe, main], [probe, main], ...
    // Odd ssync is main and even ssync is probe. Note that we dont check encoder btw. [probe, main] ssync's.
    //  [probe, main] only check ssync low time!
    assign main_ssync = ssync_cnt[0];

    assign enc_orig_reached =
               (i_enc == enc_lower_boundary && i_direction == 0) ||
               (i_enc == enc_upper_boundary && i_direction == 1);

    assign dir0_in_roi = (i_enc >= roi_enc_dir0_low_bound) && (i_enc <= roi_enc_dir0_up_bound);
    assign dir1_in_roi = (i_enc >= roi_enc_dir1_low_bound) && (i_enc <= roi_enc_dir1_up_bound);

    assign enc_in_roi = roi_enable && (direction ? dir1_in_roi : dir0_in_roi);

    always_ff @( posedge clk, negedge rst_n ) begin : blockName
      if (!rst_n) begin
        roi_enc_dir0_low_bound <= roi_enc_lb;
        roi_enc_dir0_up_bound <= roi_enc_ub;
        roi_enc_dir1_low_bound <= roi_enc_lb;
        roi_enc_dir1_up_bound <= roi_enc_ub;
      end
      else begin
        roi_enc_dir0_low_bound <= roi_enc_lb;
        roi_enc_dir0_up_bound <= roi_enc_lb + roi_enc_span;
        roi_enc_dir1_up_bound <= roi_enc_ub;
        roi_enc_dir1_low_bound <= roi_enc_ub - roi_enc_span;
      end
    end

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            curr_state <= IDLE;
            t_trgs <= '0;
            n_ss <= '0;
            n_trg <= '0;
            t_trg <= '0;
            t_trgh <= '0;
            t_ptrg <= '0;
            t_ptrgs <= '0;
            t_ptrge <= '0;
            t_ptrgh <= '0;
            t_ssynl <= '0;
            t_ssyne <= '0;
            t_fsynl <= '0;
            trg_offset <= '0;
            enc_push <= '0;
            sel <= '0;

            f_sync <= '0;
            s_sync <= '0;
            trg <= '0;
            pst_trg <= '0;

            lut_idx <= IDX_F_START;
            enc_temp <= '0;
            skip_n_ssync <= '0;
            cnt_timer <= '0;
            ss_cnt <= '0;

            ssync_cnt <= '0;

            direction_temp <= '0;
            
            enc_inc_int <= 200;
        end
        else begin
            cnt_timer <= '0;
            //ss_cnt <= '0;
            case (curr_state)
                IDLE:
                    begin : state_idle
                        t_trgs <= '0;
                        n_ss <= '0;
                        n_trg <= '0;
                        t_trg <= '0;
                        t_trgh <= '0;
                        trg_offset <= '0;
                        enc_push <= '0;
                        t_ptrg <= '0;
                        t_ptrgs <= '0;
                        t_ptrge <= '0;
                        t_ptrgh <= '0;
                        t_ssynl <= '0;
                        t_ssyne <= '0;
                        t_fsynl <= '0;

                        enc_temp <= i_enc;
                        skip_n_ssync <= '0;

                        s_sync <= '0;
                        trg <= '0;
                        pst_trg <= '0;
                        sel <= '0;

                        cnt_timer <= '0;
                        ss_cnt <= '0;
                        ssync_cnt <= '0;

                        enc_inc_int <= enc_inc;

                        if (sync_gen_enb && i_comrdy) begin
                            direction_temp <= i_direction;
                            if (enc_orig_reached || ~enc_pos_chk) begin
                                curr_state <= F_START;
                                t_ssyns <= lut_rdata[11:0] - 1'b1;
                                lut_idx <= IDX_S_START;
                                f_sync <= 1'b1;

                            end
                        end
                        else if (sw_f_sync) begin
                            curr_state <= SW_FSYNC;
                            f_sync <= 1'b1;
                        end
                        else begin
                            curr_state <= IDLE;
                            t_ssyns <= '0;
                            lut_idx <= IDX_F_START;
                            f_sync <= 1'b0;
                        end
                    end : state_idle

                F_START:
                    begin : state_f_start
                        ssync_cnt <= '0;
                        enc_inc_int <= enc_inc;

                        if (~|t_ssyns) begin
                            curr_state <= S_START;
                            t_trgs <= lut_rdata[11:0] - 1'b1;
                            n_ss   <= lut_rdata[25:12] - 1'b1;
                            n_trg  <= prob_trig_count - 1'b1;
                            // n_trg  <= lut_rdata[31:26] - 1'b1;
                            lut_idx <= IDX_TRG;

                            enc_temp <= i_enc;
                            s_sync <= 1'b1;
                        end
                        else begin
                            curr_state <= F_START;
                            t_ssyns <= t_ssyns - 1'b1;
                            s_sync <= 1'b0;
                        end
                    end : state_f_start

                S_START:
                    begin : state_s_start
                        if (enc_pos_chk && enc_inc_int != 16'd0 && enc_anchor_reached) begin
                            enc_temp <= i_enc;
                            skip_n_ssync <= skip_n_ssync + 1'b1;
                        end

                        if (~|t_trgs) begin
                            curr_state <= TRIG;
                            t_trg <= lut_rdata[11:0] - 1'b1;
                            t_trgh <= lut_rdata[19:12] - 1'b1;
                            trg_offset <= lut_rdata[26:20];
                            enc_push <= lut_rdata[27];
                            sel <= lut_rdata[31:28];
                            lut_idx <= lut_idx + 1'b1;
                        end
                        else begin
                            curr_state <= S_START;
                            t_trgs <= t_trgs - 1'b1;
                            t_trg <= t_trg;
                            t_trgh <= t_trgh;
                            trg_offset <= trg_offset;
                            enc_push <= '0;
                            sel <= sel;
                            lut_idx <= IDX_TRG;
                        end
                    end : state_s_start

                TRIG:
                    begin : state_trig
                        if (enc_pos_chk && enc_inc_int != 16'd0 && enc_anchor_reached) begin
                            enc_temp <= i_enc;
                            skip_n_ssync <= skip_n_ssync + 1'b1;
                        end

                        lut_idx <= ~|n_trg ? IDX_PSTG : (cnt_timer == TMR_CNT_W'(t_trg)) ? (lut_idx + 1'b1) : lut_idx;

                        if (cnt_timer == TMR_CNT_W'(t_trg)) begin
                            if (~|n_trg) begin
                                curr_state <= PSTRG;

                                t_ptrge <= lut_rdata[11:0] - 1'b1;
                                t_ptrgh <= lut_rdata[19:12] - 1'b1;
                                t_ptrgs <= lut_rdata[26:20] - 1'b1;
                                t_ptrg  <= 12'(lut_rdata[11:0] + lut_rdata[26:20] - 1'b1);

                                t_trg <= '0;
                                t_trgh <= '0;
                                trg_offset <= '0;
                                enc_push <= '0;
                                sel <= '0;
                            end
                            else begin
                                curr_state <= TRIG;

                                t_trg <= lut_rdata[11:0] - 1'b1;
                                t_trgh <= lut_rdata[19:12] - 1'b1;
                                trg_offset <= lut_rdata[26:20];
                                enc_push <= lut_rdata[27];
                                sel <= lut_rdata[31:28];

                                n_trg <= n_trg - 1'b1;
                            end
                        end
                        else begin
                            curr_state <= TRIG;

                            cnt_timer <= cnt_timer + 1'b1;
                            trg <= (cnt_timer >= TMR_CNT_W'(trg_offset)) && (cnt_timer <= TMR_CNT_W'(trg_offset + t_trgh));
                            enc_push <= '0;
                            sel <= sel;
                        end
                    end : state_trig

                PSTRG:
                    begin : state_pstrg
                        if (enc_pos_chk && enc_inc_int != 16'd0 && enc_anchor_reached) begin
                            enc_temp <= i_enc;
                            skip_n_ssync <= skip_n_ssync + 1'b1;
                        end

                        if (cnt_timer == TMR_CNT_W'(t_ptrg)) begin
                            t_ptrgs <= '0;
                            t_ptrge <= '0;
                            t_ptrgh <= '0;
                            t_ptrg <= '0;
                            s_sync <= 1'b0;
                            if (ss_cnt == n_ss || ss_cnt >= N_SS_W'(n_ss - skip_n_ssync)) begin
                                curr_state <= S_END;
                                enc_temp <= '0;
                                skip_n_ssync <= '0;
                                t_ssyne <= lut_rdata[11:0] - 1'b1;
                            end
                            else begin
                                curr_state <= SS_LOW;
                                t_ssynl <= lut_rdata[19:0] - 1'b1;
                                ssync_cnt <= ssync_cnt + 1; // increment ssync count
                                //n_ss <= n_ss >= N_SS_W'(1'b1 + skip_n_ssync) ? N_SS_W'(n_ss - 1'b1 - skip_n_ssync) : 14'd0;
                            end
                        end
                        else begin
                            curr_state <= PSTRG;
                            lut_idx <= (ss_cnt == n_ss) ? IDX_S_END : IDX_SS_RSTRT;
                            pst_trg <= (cnt_timer >= TMR_CNT_W'(t_ptrgs)) && (cnt_timer <= TMR_CNT_W'(t_ptrgs + t_ptrgh));
                            cnt_timer <= cnt_timer + 1'b1;
                        end
                    end: state_pstrg

                SS_LOW:
                    begin : state_ss_low
                        lut_idx <= IDX_S_START;

                        if (~|t_ssynl) begin
                            curr_state <= (main_ssync && enc_pos_chk) ? SS_RSTRT : SS_RSTRT_NOWAIT;
                        end
                        else begin
                            curr_state <= SS_LOW;
                            t_ssynl <= t_ssynl - 1'b1;
                        end
                    end : state_ss_low

                SS_RSTRT:
                    begin : state_ss_rstrt
                        if (enc_anchor_reached) begin
                            curr_state <= S_START;
                            enc_inc_int <= enc_in_roi ? roi_enc_inc : enc_inc;
                            t_trgs <= lut_rdata[11:0] - 1'b1;
                            n_trg <= lut_rdata[31:26] - 1'b1;
                            enc_temp <= i_enc;
                            ss_cnt <= ss_cnt < N_SS_W'(n_ss - skip_n_ssync) ? N_SS_W'(ss_cnt + 1'b1 + skip_n_ssync) : n_ss;
                            skip_n_ssync <= '0;
                            s_sync <= 1'b1;
                        end
                        else begin
                            curr_state <= SS_RSTRT;
                        end
                    end : state_ss_rstrt

                SS_RSTRT_NOWAIT:
                    begin : state_ss_rstrt_nowait
                        curr_state <= S_START;
                        t_trgs <= lut_rdata[11:0] - 1'b1;
                        n_trg <= main_ssync ? lut_rdata[31:26] - 1'b1 : prob_trig_count - 1'b1;
                        ss_cnt <= ss_cnt < N_SS_W'(n_ss - skip_n_ssync) ? N_SS_W'(ss_cnt + 1'b1 + skip_n_ssync) : n_ss;
                        skip_n_ssync <= '0;
                        s_sync <= 1'b1;
                    end : state_ss_rstrt_nowait

                S_END:
                    begin : state_s_end
                        ss_cnt <= '0;
                        n_ss <= '0;
                        if (~|t_ssyne) begin
                            curr_state <= F_END;

                            t_fsynl <= lut_rdata[19:0] - 1'b1;

                            f_sync <= 1'b0;
                        end
                        else begin
                            curr_state <= S_END;
                            lut_idx <= IDX_F_END;
                            t_ssyne <= t_ssyne - 1'b1;
                        end

                    end : state_s_end

                F_END:
                    begin : state_f_end
                        if (~|t_fsynl) begin
                            if ((enc_orig_reached && direction_changed) || ~enc_pos_chk) begin
                                if (sync_gen_enb && i_comrdy) begin
                                    curr_state <= F_START;
                                    lut_idx <= IDX_S_START;
                                    f_sync <= 1'b1;
                                    t_ssyns <= lut_rdata[11:0] - 1'b1;

                                    direction_temp <= i_direction;
                                end
                                else begin
                                    curr_state <= IDLE;
                                    t_ssyns <= '0;
                                end
                            end
                            else begin
                                curr_state <= F_END;
                            end
                        end
                        else begin
                            curr_state <= F_END;
                            t_fsynl <= t_fsynl - 1'b1;
                            lut_idx <= IDX_F_START;
                        end
                    end : state_f_end

                SW_FSYNC:
                    begin : state_sw_fsync
                        if (~sw_f_sync) begin
                            curr_state <= IDLE;
                            f_sync <= 1'b0;
                        end
                        else begin
                            curr_state <= SW_FSYNC;
                            f_sync <= 1'b1;
                        end
                    end : state_sw_fsync

                default: begin
                  curr_state <= IDLE;
                  f_sync <= '0;
                  s_sync <= '0;
                  trg <= '0;
                  pst_trg <= '0;
                end
            endcase
        end
    end

    function [31:0] abs;
        input [31:0] orig;
        begin
            abs = orig[31] ? -orig : orig;
        end
    endfunction

endmodule
