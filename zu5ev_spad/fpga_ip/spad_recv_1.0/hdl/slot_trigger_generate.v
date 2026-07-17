
`timescale 1 ns / 1 ps

module slot_trigger_generate
#(
  parameter TRIGER_PULSE_WIDTH = 25
)
(
  input wire aclk,
  input wire aresetn,

  input wire s_axis_tvalid,
  output wire s_axis_tready,

  output wire m_axis_tvalid,
  input wire m_axis_tready,

  input wire [7:0] nr_trigger,
  input wire [15:0] trigger_interval,

  output wire s_sync,
  output wire trg_i,
  output wire pst_trg
);

  reg s_axis_tready_r, s_axis_tready_next;
  assign s_axis_tready = s_axis_tready_r;

  reg m_axis_tvalid_r, m_axis_tvalid_next;
  assign m_axis_tvalid = m_axis_tvalid_r;

  reg s_sync_r, s_sync_next;
  assign s_sync = s_sync_r;
  reg trg_i_gen_r, trg_i_gen_next;
  reg pst_trg_gen_r, pst_trg_gen_next;

  localparam 
    TRIGGER_START_LENGTH = 6, // minumum 25ns
    PST_TRIGGER_INTERVAL = 400, // minimum 125ns
    S_SYNC_LOW_INTERVAL = 1001; // minimum 5us

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_START = 1,
    STATE_TRIGGER = 2,
    STATE_PST_TRIGGER = 3,
    STATE_END = 4;

  reg [2:0] state_r, state_next;

  reg [15:0] counter_r, counter_next;
  reg [7:0] trigger_counter_r, trigger_counter_next;


  always @* begin
    state_next = STATE_IDLE;

    s_axis_tready_next = s_axis_tready & ~m_axis_tvalid;
    m_axis_tvalid_next = m_axis_tvalid & ~m_axis_tready;
    s_sync_next = s_sync_r;
    trg_i_gen_next = 0;
    pst_trg_gen_next = 0;
    trigger_counter_next = trigger_counter_r;

    counter_next = counter_r - 1;

    case (state_r)
      STATE_IDLE: begin
        s_axis_tready_next = ~m_axis_tvalid;
        if (s_axis_tready & s_axis_tvalid) begin
          s_axis_tready_next = 0;
          state_next = STATE_START;

          s_sync_next = 1;
          counter_next = TRIGGER_START_LENGTH;
        end
      end

      STATE_START: begin
        state_next = STATE_START;

        if (counter_r == 0) begin
          trg_i_gen_next = 1;
          counter_next = trigger_interval;
          trigger_counter_next = nr_trigger;
          state_next = STATE_TRIGGER;
        end
      end

      STATE_TRIGGER: begin
        state_next = STATE_TRIGGER;

        if (counter_r == 0) begin
          if (trigger_counter_r == 0) begin
            counter_next = PST_TRIGGER_INTERVAL;
            pst_trg_gen_next = 1;
            state_next = STATE_PST_TRIGGER;
          end
          else begin
            trigger_counter_next = trigger_counter_r - 1;
            trg_i_gen_next = 1;
            counter_next = trigger_interval;
            state_next = STATE_TRIGGER;
          end
        end
      end

      STATE_PST_TRIGGER: begin
        state_next = STATE_PST_TRIGGER;

        if (counter_r == 0) begin
          s_sync_next = 0;
          counter_next = S_SYNC_LOW_INTERVAL;
          state_next = STATE_END;
        end
      end

      STATE_END: begin
        state_next = STATE_END;

        if (counter_r == 0) begin
          m_axis_tvalid_next = 1;
          state_next = STATE_IDLE;
        end
      end

      default: ;
    endcase
  end


  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= STATE_IDLE;
      s_axis_tready_r <= 0;
      m_axis_tvalid_r <= 0;
      s_sync_r <= 0;
      trg_i_gen_r <= 0;
      pst_trg_gen_r <= 0;
      trigger_counter_r <= 0;
      counter_r <= 0;
    end
    else begin
      state_r <= state_next;
      s_axis_tready_r <= s_axis_tready_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      s_sync_r <= s_sync_next;
      trg_i_gen_r <= trg_i_gen_next;
      pst_trg_gen_r <= pst_trg_gen_next;
      trigger_counter_r <= trigger_counter_next;
      counter_r <= counter_next;
    end
  end


  pulse_generate #(
    .PWIDTH(25)
  ) pst_trg_generate_inst (
    .clk(aclk),
    .rst_n(aresetn),
    .g_enable(pst_trg_gen_r),
    .g_output(pst_trg)
  );

  pulse_generate #(
    .PWIDTH(25)
  ) trg_i_generate_inst (
    .clk(aclk),
    .rst_n(aresetn),
    .g_enable(trg_i_gen_r),
    .g_output(trg_i)
  );
  
endmodule