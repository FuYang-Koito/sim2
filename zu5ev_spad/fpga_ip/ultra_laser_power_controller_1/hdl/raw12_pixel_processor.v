

module raw12_pixel_processor #(
  parameter integer C_s_axis_TDATA_WIDTH = 32,
  parameter integer C_PIXEL_PER_LINE = 192
)
(
  // AXIS slave for RAW12 MIPI data
  input wire                              s_axis_aclk,
  input wire                              s_axis_aresetn,
  output wire                             s_axis_tready,
  input wire [C_s_axis_TDATA_WIDTH-1 : 0] s_axis_tdata,
  input wire                              s_axis_tlast,
  input wire                              s_axis_tvalid,

  // threshold on `ref_max_intensity` field for each pixel
  //  `ref_max_intensity > threshold` indicates a retro return
  input wire [15:0]                       threshold,

  // enable retro detection ?
  input wire                              enable,

  // output lp mask
  output wire [23:0]      maxis_ap_pxl_tdata,
  output wire             maxis_ap_pxl_tvalid,
  input  wire             maxis_ap_pxl_tready,

  // output lp mask
  output wire [C_PIXEL_PER_LINE-1:0]      maxis_laser_lpmask,
  output wire                             maxis_lpmask_tvalid,
  input  wire                             maxis_lpmask_tready
);

/*
typedef logic[11:0] uint12_t;

struct range_mode_pixel {
  // Common header (5 tdata words)
  uint12_t id;
  uint12_t threshold_0;

  uint12_t threshold_1;
  uint12_t threshold_2;

  uint12_t bn;
  uint12_t sum_bi;

  uint12_t ref_max_inten;
  uint12_t ref_max_pos;

  uint12_t far_max_inten;
  uint12_t max_bi;

  // Unique info (6 * 3 = 18 AXIS tdata words)
  struct {
    uint12_t peak_inten;
    uint12_t peak_pos;

    uint12_t hf_start_i;  // integer
    uint12_t hf_start_f;  // fractional

    uint12_t hf_end_i;    // integer
    uint12_t hf_end_f;    // fractional

    uint12_t echo_start;
    uint12_t echo_end;

    uint12_t valley_min_strength;
    uint12_t far_peak_pos;

    uint12_t peak_min_strength;
    uint12_t flags;
  } echo[3];
};
*/

reg [C_PIXEL_PER_LINE-1:0] staging_lpmask_reg;
reg [C_PIXEL_PER_LINE-1:0] laser_lpmask_reg;

localparam [2:0] S_IDLE = 0,// only go back to idle when none data is consumed or 192 pixels has been consumed
                 S_SOP = 1, // start of pixel data
                 S_COMMON_HDR = 2,
                 S_UNIQ_INFO = 3,
                 S_CHK_VALUE = 4,
                 S_WAIT_LAST = 5,
                 S_DONE = 6;

reg [2:0]  state_reg = S_IDLE, state_next;

reg [7:0]  frame_ptr_reg = 0, frame_ptr_next;
reg [7:0]  uniq_info_last_reg = 8'd17, uniq_info_last_next;
reg [7:0]  pixel_id_reg = 0, pixel_id_next;

reg [15:0] ref_max_intensity_reg, ref_max_intensity_next;
reg [15:0] echo_intensity_reg, echo_intensity_next;

reg s_axis_tready_reg, s_axis_tready_next;
reg maxis_lpmask_tvalid_reg, maxis_lpmask_tvalid_next;

reg maxis_ap_pxl_tvalid_reg, maxis_ap_pxl_tvalid_next;

reg do_chk_pxl, do_new_lpmask;

wire is_last_pxl; // IMX459 MIPI pack 18 pixels in one line (crc16 is appended to tail of it)

always @(*) begin

  state_next = S_IDLE;
  frame_ptr_next = frame_ptr_reg;
  pixel_id_next = pixel_id_reg;
  ref_max_intensity_next = ref_max_intensity_reg;
  echo_intensity_next = echo_intensity_reg;
  uniq_info_last_next = uniq_info_last_reg;

  s_axis_tready_next = 1'b0;

  do_chk_pxl = 1'b0;

  do_new_lpmask = 1'b0;

  maxis_lpmask_tvalid_next = maxis_lpmask_tvalid_reg & ~maxis_lpmask_tready;

  maxis_ap_pxl_tvalid_next = maxis_ap_pxl_tvalid_reg & ~maxis_ap_pxl_tready;

  case (state_reg)
    S_IDLE: begin
      if (s_axis_tvalid)
        begin
          state_next = (enable && pixel_id_reg == 8'd0) ? S_SOP : S_WAIT_LAST;
        end
      else
        state_next = S_IDLE;
    end

    S_SOP: begin
      s_axis_tready_next = 1'b1;
      frame_ptr_next = 8'd0;
      state_next = S_COMMON_HDR;
    end

    S_COMMON_HDR: begin
      if (s_axis_tready && s_axis_tvalid)
        begin
          frame_ptr_next = frame_ptr_reg + 8'd1;

          if (frame_ptr_reg == 8'd0) begin
            pixel_id_next = s_axis_tdata[7:0];
          end

          if (frame_ptr_reg == 8'd3) begin
            ref_max_intensity_next = s_axis_tdata[15:0];
          end

          if (frame_ptr_reg == 8'd4)
            begin
              s_axis_tready_next = 1'b0;
              state_next = S_CHK_VALUE;
            end
          else
            begin
              s_axis_tready_next = 1'b1;
              state_next = S_COMMON_HDR;
            end
        end
      else
        begin
          s_axis_tready_next = 1'b1;
          state_next = S_COMMON_HDR;
        end
    end

    S_CHK_VALUE:
      begin
        do_chk_pxl = 1'b1;
        s_axis_tready_next = 1'b1;
        frame_ptr_next = 8'd0;
        uniq_info_last_next = is_last_pxl ? 8'd19 : 8'd17;
        state_next = S_UNIQ_INFO;
      end

    S_UNIQ_INFO: begin
      s_axis_tready_next = 1'b1;

      if (s_axis_tready && s_axis_tvalid)
        begin
          frame_ptr_next = frame_ptr_reg + 8'd1;

          if (frame_ptr_reg == 8'd0)
            begin
              echo_intensity_next = s_axis_tdata[15:0];
              maxis_ap_pxl_tvalid_next = 1'b1;
            end

          if (frame_ptr_reg == uniq_info_last_reg)
            begin
              s_axis_tready_next = 1'b0;

              if (pixel_id_reg == C_PIXEL_PER_LINE-1) // one line is 192 pixels
                begin
                  do_new_lpmask = 1'b1; // make staing lpmask effective
                  pixel_id_next = 8'd0;
                  maxis_lpmask_tvalid_next = 1'b1;
                  state_next = s_axis_tlast ? S_DONE : S_WAIT_LAST; // discard any data after this or it is done
                end
              else
                begin
                  state_next = S_SOP;
                end
            end
          else
            state_next = S_UNIQ_INFO;
        end
      else
        begin
          state_next = S_UNIQ_INFO;
        end
    end

    S_WAIT_LAST: begin
      s_axis_tready_next = 1'b1;

      if (s_axis_tready && s_axis_tvalid && s_axis_tlast)
        begin
          s_axis_tready_next = 1'b0;
          state_next = S_IDLE;
        end
      else
        state_next = S_WAIT_LAST;
    end

    S_DONE: begin
      state_next = S_IDLE;
    end

    default: state_next = S_IDLE;
  endcase

end


always @(posedge s_axis_aclk) begin
  if (s_axis_aresetn == 0)
    begin
      state_reg <= S_IDLE;
      frame_ptr_reg <= 0;
      pixel_id_reg <= 0;
      ref_max_intensity_reg <= 0;
      echo_intensity_reg <= 0;
      s_axis_tready_reg <= 0;
      staging_lpmask_reg <= 0;
      laser_lpmask_reg <= 0;
      maxis_lpmask_tvalid_reg <= 0;
      maxis_ap_pxl_tvalid_reg <= 0;
      uniq_info_last_reg <= 8'd17;
    end
  else
    begin
      state_reg <= state_next;
      frame_ptr_reg <= frame_ptr_next;
      pixel_id_reg <= pixel_id_next;
      ref_max_intensity_reg <= ref_max_intensity_next;
      echo_intensity_reg <= echo_intensity_next;
      s_axis_tready_reg <= s_axis_tready_next;
      maxis_lpmask_tvalid_reg <= maxis_lpmask_tvalid_next;
      maxis_ap_pxl_tvalid_reg <= maxis_ap_pxl_tvalid_next;
      uniq_info_last_reg <= uniq_info_last_next;

      if (do_chk_pxl) begin
        staging_lpmask_reg[pixel_id_reg] <= (ref_max_intensity_reg > threshold) ? 1'b1 : 1'b0;
      end

      if (do_new_lpmask) begin
        laser_lpmask_reg <= staging_lpmask_reg;
      end
    end
end

assign is_last_pxl = &pixel_id_reg[2:0];

assign s_axis_tready = s_axis_tready_reg;

assign maxis_laser_lpmask = laser_lpmask_reg;
assign maxis_lpmask_tvalid = maxis_lpmask_tvalid_reg;

assign maxis_ap_pxl_tvalid = maxis_ap_pxl_tvalid_reg;
assign maxis_ap_pxl_tdata = {pixel_id_reg, echo_intensity_reg};

endmodule