`timescale 1 ns / 1 ps

module charge_pulse_generate
#(
  parameter MAX_CHARGE_CYCLE_COUNT = 350
)
(
  input wire aclk,
  input wire aresetn,

  input wire s_axis_tvalid,
  output wire s_axis_tready,
  input wire [15:0] s_axis_tdata,

  output wire charge
);

  assign s_axis_tready = 1;

  reg [8:0] charge_counter_r, charge_counter_next;

  reg charge_r, charge_next;
  assign charge = charge_r;

  localparam [2:0]
    STATE_IDLE = 0,
    STATE_HIGH = 1;

  reg [2:0] state_r, state_next;

  always @* begin
    state_next = STATE_IDLE;

    charge_counter_next = charge_counter_r - 1;
    charge_next = 0;

    case (state_r)
      STATE_IDLE: begin
        state_next = STATE_IDLE;

        if (s_axis_tvalid) begin
          state_next = STATE_HIGH;
          charge_counter_next = s_axis_tdata >= MAX_CHARGE_CYCLE_COUNT ? MAX_CHARGE_CYCLE_COUNT : s_axis_tdata[8:0];
        end
      end

      STATE_HIGH: begin
        state_next = STATE_HIGH;

        charge_next = 1;
        if (charge_counter_r == 0) begin
          charge_next = 0;
          state_next = STATE_IDLE;
        end
      end

      default: ;
    endcase
  end


  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= STATE_IDLE;
      charge_counter_r <= 0;
      charge_r <= 0;
    end
    else begin
      state_r <= state_next;
      charge_counter_r <= charge_counter_next;
      charge_r <= charge_next;
    end
  end

endmodule