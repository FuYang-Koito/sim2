`timescale 1ns / 1ps

module mipi_raw12_generate
#(
  parameter MAX_PIXEL_ID = 191,
  parameter MAX_DATA_WORD_ID = 255
)
(
  input wire axis_aclk,
  input wire axis_aresetn,

  input wire data_trigger,

  output wire m_axis_tvalid,
  input wire m_axis_tready,
  output wire [47:0] m_axis_tdata,
  output wire [9:0] m_axis_tdest,
  output wire m_axis_tlast,
  output wire m_axis_tuser
);

  integer ii;
  genvar jj;

  assign m_axis_tdest = {6'h2C, 4'h0};
  assign m_axis_tuser = 0;  // frame start

  reg [7:0] pixel_counter_r, pixel_counter_next;
  reg [7:0] word_counter_r, word_counter_next;

  reg [11:0] hist_sample_data_r [3:0];
  reg [11:0] hist_sample_data_next [3:0];

  reg m_axis_tlast_r, m_axis_tlast_next;
  reg m_axis_tvalid_r, m_axis_tvalid_next;
  assign m_axis_tlast = m_axis_tlast_r;
  assign m_axis_tvalid = m_axis_tvalid_r;

generate
  for (jj = 0; jj < 4; jj = jj + 1) begin
    assign m_axis_tdata[jj*12 +: 12] = hist_sample_data_r[jj];
  end
endgenerate

  reg [1:0] test_pattern_state_r, test_pattern_state_next;
  reg data_trigger_r, data_trigger_next;

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_PIXEL_HEADER = 1,
    STATE_DATA_TX = 2,
    STATE_FINISH_TX = 3;

  reg [2:0] state_r, state_next;


  always @* begin
    state_next = STATE_IDLE;

    pixel_counter_next = pixel_counter_r;
    word_counter_next = word_counter_r;

    for (ii = 0; ii < 4; ii = ii + 1) begin
      hist_sample_data_next[ii] = hist_sample_data_r[ii];
    end
    m_axis_tlast_next = m_axis_tlast_r;
    m_axis_tvalid_next = m_axis_tvalid & ~m_axis_tready;
    test_pattern_state_next = test_pattern_state_r;
    data_trigger_next = data_trigger;

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;
        if (~data_trigger_r & data_trigger & ~m_axis_tvalid) begin
          pixel_counter_next = 0;
          word_counter_next = 0;
          test_pattern_state_next = test_pattern_state_r + 1;

          state_next = STATE_PIXEL_HEADER;
        end
      end

      STATE_PIXEL_HEADER: begin
        state_next = STATE_PIXEL_HEADER;

        for (ii = 0; ii < 4; ii = ii + 1) begin
          hist_sample_data_next[ii] = {4'h0, pixel_counter_r};  // pixel header ID
        end
        m_axis_tvalid_next = 1;
        m_axis_tlast_next = 0;

        if (m_axis_tvalid & m_axis_tready) begin
          state_next = STATE_DATA_TX;

          for (ii = 0; ii < 4; ii = ii + 1) begin
            if (test_pattern_state_r[1]) begin
              hist_sample_data_next[ii] = hist_sample_data_r[ii] + ii;
            end
            else begin
              hist_sample_data_next[ii] = hist_sample_data_r[ii] - ii;
            end
          end
          m_axis_tvalid_next = 1;
          m_axis_tlast_next = 0;
        end
      end

      STATE_DATA_TX: begin
        state_next = STATE_DATA_TX;

        if (m_axis_tvalid & m_axis_tready) begin
          for (ii = 0; ii < 4; ii = ii + 1) begin
            if (test_pattern_state_r[1]) begin
              if (test_pattern_state_r[0]) begin
                hist_sample_data_next[ii] = hist_sample_data_r[ii] + 4;
              end
              else begin
                hist_sample_data_next[ii] = hist_sample_data_r[ii] + 32;
              end
            end
            else begin
              if (test_pattern_state_r[0]) begin
                hist_sample_data_next[ii] = hist_sample_data_r[ii] - 4;
              end
              else begin
                hist_sample_data_next[ii] = hist_sample_data_r[ii] - 32;
              end
            end
          end

          m_axis_tvalid_next = 1;
          // TLast and next pixel
          if (word_counter_r == MAX_DATA_WORD_ID) begin
            m_axis_tlast_next = 1;
            state_next = STATE_FINISH_TX;
          end
          else begin
            m_axis_tlast_next = 0;
            word_counter_next = word_counter_r + 1;
          end
        end
      end

      STATE_FINISH_TX: begin
        state_next = STATE_FINISH_TX;

        if (m_axis_tvalid & m_axis_tready) begin
            if (pixel_counter_r == MAX_PIXEL_ID) begin
              state_next = STATE_IDLE;
            end
            else begin
              state_next = STATE_PIXEL_HEADER;
              pixel_counter_next = pixel_counter_r + 1;
              word_counter_next = 0;
            end
        end
      end

      default: ;
    endcase
  end


  always @(posedge axis_aclk) begin
    if (!axis_aresetn) begin
      state_r <= STATE_IDLE;
      pixel_counter_r <= 0;
      word_counter_r <= 0;
      m_axis_tlast_r <= 0;
      m_axis_tvalid_r <= 0;
      test_pattern_state_r <= 0;
      data_trigger_r <= 0;
      for (ii = 0; ii < 4; ii = ii + 1) begin
        hist_sample_data_r[ii] <= 0;
      end
    end
    else begin
      state_r <= state_next;
      pixel_counter_r <= pixel_counter_next;
      word_counter_r <= word_counter_next;
      m_axis_tlast_r <= m_axis_tlast_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      test_pattern_state_r <= test_pattern_state_next;
      data_trigger_r <= data_trigger_next;
      for (ii = 0; ii < 4; ii = ii + 1) begin
        hist_sample_data_r[ii] <= hist_sample_data_next[ii];
      end
    end
  end

endmodule
