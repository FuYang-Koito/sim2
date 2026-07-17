`timescale 1 ns / 1 ps

module charge_control
(
  input wire aclk,
  input wire aresetn,
  input wire enable,

  input  wire trg_i,
  output wire trg_o,

  input wire [15:0] charge_time,
  input wire [15:0] period,
  input wire [7:0]  trg_o_width,

  output wire        m_axis_tvalid,
  input wire         m_axis_tready,
  output wire [15:0] m_axis_tdata
);

  reg trg_i_r, trg_i_next;
  reg trg_o_r, trg_o_next;

  reg m_axis_tvalid_r, m_axis_tvalid_next;
  reg [15:0] m_axis_tdata_r, m_axis_tdata_next;

  reg [15:0] down_counter_r, down_counter_next;

  reg [15:0] charge_time_reg, period_reg;
  reg [7:0]  trg_o_width_reg;

  always @(posedge aclk) begin
    if (!aresetn) begin
      charge_time_reg <= 50; // 100ns
      period_reg <= 30;      // 300ns
      trg_o_width_reg <= 3;  // 30ns
    end else begin
      charge_time_reg <= charge_time;
      period_reg <= period;
      trg_o_width_reg <= trg_o_width;
    end
  end

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_WAIT_CHARGE = 1,
    STATE_WAIT_POST_CHARGE = 2;

  reg [2:0] state_r, state_next;

  always @* begin
    state_next = STATE_IDLE;
    trg_i_next = trg_i;

    m_axis_tvalid_next = m_axis_tvalid_r & ~m_axis_tready;
    m_axis_tdata_next = m_axis_tdata_r;

    down_counter_next = down_counter_r > 0 ? down_counter_r - 1 : 0;

    trg_o_next = 0;

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;

        if (~trg_i_r & trg_i) begin
          // assuming m_axis_tvalid must be 0 here
          m_axis_tvalid_next = enable;
          m_axis_tdata_next = charge_time_reg;
          down_counter_next = period_reg;
          state_next = STATE_WAIT_CHARGE;
        end
      end

      STATE_WAIT_CHARGE: begin
        state_next = STATE_WAIT_CHARGE;

        if (down_counter_r == 0) begin
          down_counter_next = trg_o_width_reg;
          state_next = STATE_WAIT_POST_CHARGE;
        end
      end

      STATE_WAIT_POST_CHARGE: begin
        state_next = STATE_WAIT_POST_CHARGE;
        trg_o_next = 1;

        if (down_counter_r == 0) begin
          state_next = STATE_IDLE;
        end
      end

      default: ;
    endcase
  end

  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= STATE_IDLE;
      trg_i_r <= 0;
      trg_o_r <= 0;
      m_axis_tvalid_r <= 0;
      m_axis_tdata_r <= 0;
      down_counter_r <= 0;
    end
    else begin
      state_r <= state_next;
      trg_i_r <= trg_i_next;
      trg_o_r <= trg_o_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      m_axis_tdata_r <= m_axis_tdata_next;
      down_counter_r <= down_counter_next;
    end
  end

  assign m_axis_tvalid = m_axis_tvalid_r;
  assign m_axis_tdata = m_axis_tdata_r;

  assign trg_o = trg_o_r;

endmodule