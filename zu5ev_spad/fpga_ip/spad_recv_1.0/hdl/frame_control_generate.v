
`timescale 1 ns / 1 ps

module frame_control_generate
#(
  TRIGER_PULSE_WIDTH = 25
)
(
  input wire aclk,
  input wire aresetn,

  input wire external_trigger,

  input wire [7:0] nr_slot,
  input wire [7:0] nr_trigger,
  input wire [15:0] trigger_interval,
  input wire [23:0] slot_interval,

  output wire f_sync,
  output wire s_sync,
  output wire trg_i,
  output wire pst_trg
);


  localparam
    SLOT_START_INTERVAL = 161;  // t_ssyns: minimum 800ns


  reg f_sync_r, f_sync_next;
  assign f_sync = f_sync_r;

  reg [7:0] slot_counter_r, slot_counter_next;

  reg external_trigger_r, external_trigger_next;

  reg [23:0] counter_r, counter_next;

  reg slot_start_tvalid_r, slot_start_tvalid_next;
  wire slot_start_tready;

  reg slot_end_tready_r, slot_end_tready_next;
  wire slot_end_tvalid;

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_START = 1,
    STATE_SLOT_START = 2,
    STATE_SLOT_END = 3;

  reg [2:0] state_r, state_next;


  always @* begin
    state_next = STATE_IDLE;

    f_sync_next = f_sync_r;
    slot_counter_next = slot_counter_r;
    external_trigger_next = external_trigger;
    slot_start_tvalid_next = slot_start_tvalid_r & ~slot_start_tready;
    slot_end_tready_next = slot_end_tready_r & ~slot_end_tvalid;

    if (counter_r > 0) begin
      counter_next = counter_r - 1;
    end
    else begin
      counter_next = counter_r;
    end

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;
        slot_counter_next = nr_slot;
        if (~external_trigger_r & external_trigger & ~slot_end_tvalid) begin
          state_next = STATE_START;
          f_sync_next = 1;
          counter_next = SLOT_START_INTERVAL;
        end
      end

      STATE_START: begin
        state_next = STATE_START;

        if (counter_r == 0) begin
          state_next = STATE_SLOT_START;
        end
      end

      STATE_SLOT_START: begin
        state_next = STATE_SLOT_START;

        slot_start_tvalid_next = 1;
        if (slot_start_tvalid_r & slot_start_tready) begin
          slot_start_tvalid_next = 0;
          counter_next = slot_interval;
          state_next = STATE_SLOT_END;
        end
      end

      STATE_SLOT_END: begin
        state_next = STATE_SLOT_END;

        slot_end_tready_next = (counter_r == 0);
        if (slot_end_tready_r & slot_end_tvalid) begin
          slot_end_tready_next = 0;

          if (slot_counter_r == 0) begin
            f_sync_next = 0;
            state_next = STATE_IDLE;
          end
          else begin
            slot_counter_next = slot_counter_r - 1;
            state_next = STATE_SLOT_START;
          end
        end
      end

      default: ;
    endcase
  end


  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= STATE_IDLE;
      f_sync_r <= 0;
      slot_counter_r <= 0;
      external_trigger_r <= 0;
      slot_start_tvalid_r <= 0;
      slot_end_tready_r <= 0;
      counter_r <= 0;
    end
    else begin
      state_r <= state_next;
      f_sync_r <= f_sync_next;
      slot_counter_r <= slot_counter_next;
      external_trigger_r <= external_trigger_next;
      slot_start_tvalid_r <= slot_start_tvalid_next;
      slot_end_tready_r <= slot_end_tready_next;
      counter_r <= counter_next;
    end
  end


  slot_trigger_generate #(
    .TRIGER_PULSE_WIDTH(TRIGER_PULSE_WIDTH)
  ) slot_trigger_generate_inst (
    .aclk(aclk),
    .aresetn(aresetn),

    .s_axis_tvalid(slot_start_tvalid_r),
    .s_axis_tready(slot_start_tready),
    .m_axis_tvalid(slot_end_tvalid),
    .m_axis_tready(slot_end_tready_r),

    .nr_trigger(nr_trigger),
    .trigger_interval(trigger_interval),

    .s_sync(s_sync),
    .trg_i(trg_i),
    .pst_trg(pst_trg)
  );
  
endmodule