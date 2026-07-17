
`timescale 1 ns / 1 ps

module encoder_push
(
  input wire aclk,
  input wire aresetn,

  input wire [31:0] encoder,
  input wire        encoder_dir,
  input wire        enc_push,

  input wire [63:0] tsu_timer,

  input wire [189:0] per_push_data, // data that is splitted into # of frame per push

  input wire [9:0] count_per_push,
  input wire       ssync_sel,

  output wire m_axis_tvalid,
  input wire m_axis_tready,
  output wire [63:0] m_axis_tdata,
  output wire m_axis_tlast
);

  // data fields
  reg [31:0] encoder_r, encoder_next;
  reg encoder_dir_r, encoder_dir_next;
  reg ssync_sel_r, ssync_sel_next;
  reg [63:0] tsu_timer_r, tsu_timer_next;
  reg [199:0] per_push_data_r, per_push_data_next;

  reg [9:0] count_per_push_r, count_per_push_next;

  reg enc_push_r, enc_push_next;

  reg m_axis_tvalid_r, m_axis_tvalid_next;
  reg [63:0] m_axis_tdata_r, m_axis_tdata_next;
  reg m_axis_tlast_r, m_axis_tlast_next;

  wire [19:0]  data_per_splits [0:31];

  generate
    genvar i;

    for (i = 0; i < 10; i = i + 1)
    begin : data_splits_reshape
      assign data_per_splits[9-i] = per_push_data_r[i*20 +: 20];
    end
  endgenerate

  assign m_axis_tvalid = m_axis_tvalid_r;
  assign m_axis_tdata = m_axis_tdata_r;
  assign m_axis_tlast = m_axis_tlast_r;

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_DWORD0 = 1,
    STATE_DWORD1 = 2;

  reg [2:0] state_r, state_next;

  always @* begin
    state_next = STATE_IDLE;

    encoder_next = encoder_r;
    encoder_dir_next = encoder_dir_r;
    ssync_sel_next = ssync_sel_r;
    tsu_timer_next = tsu_timer_r;
    count_per_push_next = count_per_push_r;
    enc_push_next = enc_push;

    per_push_data_next = per_push_data_r;

    m_axis_tvalid_next = m_axis_tvalid_r & ~m_axis_tready;
    m_axis_tdata_next = m_axis_tdata_r;
    m_axis_tlast_next = m_axis_tlast_r;

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;

        if (~enc_push_r & enc_push & (count_per_push != 0)) begin
          state_next = STATE_DWORD0;
          count_per_push_next = count_per_push - 1;
          encoder_next = encoder;
          encoder_dir_next = encoder_dir;
          tsu_timer_next = tsu_timer;
          per_push_data_next = {10'b0, per_push_data};
          ssync_sel_next = ssync_sel;
        end
      end

      STATE_DWORD0: begin
        state_next = STATE_DWORD0;

        if (~m_axis_tvalid | m_axis_tready) begin
          state_next = STATE_DWORD1;

          m_axis_tvalid_next = 1;

          // This is the C struct for this data from CPU's view point:
          // struct DMAW0 {
          //   uint32_t encoder;
          //   uint32_t dir          : 1;
          //   uint32_t padded1      : 7;
          //   uint32_t power        : 5;
          //   uint32_t padded2      : 3;
          //   uint32_t is_low_power : 1;
          //   uint32_t padded3      : 15;
          // };
          m_axis_tdata_next = {
            4'h0, data_per_splits[count_per_push_r[4:0]], // 3 byte  
            6'h0, ssync_sel_r, encoder_dir_r,             // 1 byte
            encoder_r                                     // 4 bytes
          };
          m_axis_tlast_next = 0;
        end
      end

      STATE_DWORD1: begin
        state_next = STATE_DWORD1;

        if (m_axis_tvalid & m_axis_tready) begin
          m_axis_tvalid_next = 1;
          m_axis_tdata_next = tsu_timer_r;
          m_axis_tlast_next = 1;

          if (count_per_push_r == 0) begin
            state_next = STATE_IDLE;
          end
          else begin
            state_next = STATE_DWORD0;
            count_per_push_next = count_per_push_r - 1;
          end
        end
      end

      default: ;
    endcase
  end


  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= STATE_IDLE;
      encoder_r <= 0;
      encoder_dir_r <= 0;
      ssync_sel_r <= 0;
      tsu_timer_r <= 0;
      count_per_push_r <= 0;
      enc_push_r <= 0;
      m_axis_tvalid_r <= 0;
      m_axis_tdata_r <= 0;
      m_axis_tlast_r <= 0;
      per_push_data_r <= 0;
    end
    else begin
      state_r <= state_next;
      encoder_r <= encoder_next;
      encoder_dir_r <= encoder_dir_next;
      ssync_sel_r <= ssync_sel_next;
      tsu_timer_r <= tsu_timer_next;
      count_per_push_r <= count_per_push_next;
      enc_push_r <= enc_push_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      m_axis_tdata_r <= m_axis_tdata_next;
      m_axis_tlast_r <= m_axis_tlast_next;
      per_push_data_r <= per_push_data_next;
    end
  end
  
endmodule
