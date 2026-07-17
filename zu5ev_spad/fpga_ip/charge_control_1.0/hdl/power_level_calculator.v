
module power_level_calculator #(
  parameter integer WIDTH = 16
) (
  input wire clk,
  input wire reset_n,

  // signal ratio + power offset LUT
  input wire        table_we,
  input wire [4:0]  table_waddr,
  input wire [31:0] table_wdata,

  // signal level (top3 sum)
  input wire [11:0] signal,
  input wire        signal_valid,

  input  wire [4:0]  power,       // current power
  output wire [4:0]  next_power,   // next power
  output wire        power_valid
);

reg [31:0] power_config_table[0:31];

always @(posedge clk) begin
  if (table_we)
    power_config_table[table_waddr] <= table_wdata;
end

localparam [2:0] S_IDLE = 0,
                 S_SATRT = 1,
                 S_SEEK = 2,
                 S_SEEK_END = 3,
                 S_NEWP = 4,
                 S_DONE = 5;

reg [2:0]  state_reg = S_IDLE, state_next;
reg [7:0]  power_reg, power_next;
reg        power_valid_reg, power_valid_next;
reg [7:0]  temp_power_reg, temp_power_next;
reg [4:0]  new_power_reg, new_power_next;
reg [4:0]  tab_ptr_reg, tab_ptr_next;
reg [11:0] signal_reg, signal_next;

wire [7:0]  power_offset;
wire [23:0] signal_level, scaled_signal;

always @(*) begin
  state_next = S_IDLE;

  power_next = power_reg;
  new_power_next = new_power_reg;
  power_valid_next = 1'b0;
  temp_power_next = temp_power_reg;
  tab_ptr_next = tab_ptr_reg;
  signal_next = signal_reg;

  case (state_reg)
    S_IDLE:
      begin
        if (signal_valid)
          begin
            signal_next = signal;
            power_next = {3'h0, power};
            state_next = S_SATRT;
          end
      end

    S_SATRT:
      begin
        tab_ptr_next = 0;
        state_next = S_SEEK;
      end

    S_SEEK:
      begin
        if ((tab_ptr_reg == 5'd31) ||
            (signal_level > scaled_signal))
          begin
            state_next = S_SEEK_END;
          end
        else
          begin
            tab_ptr_next = tab_ptr_reg + 5'd1;
            state_next = S_SEEK;
          end
      end

    S_SEEK_END:
      begin
        temp_power_next = power_offset + power_reg;
        state_next = S_NEWP;
      end

    S_NEWP:
      begin
        new_power_next = (temp_power_reg[7] != 0 || temp_power_reg == 0) ? 5'd1 :
                          (temp_power_reg > 8'd31) ? 5'd31 : temp_power_reg[4:0];
        state_next = S_DONE;  
      end

    S_DONE:
      begin
        power_valid_next = 1'b1; 
        state_next = S_IDLE;
      end

    default: state_next = S_IDLE;
  endcase
end

always @(posedge clk) begin
  if (!reset_n)
    begin
      state_reg <= S_IDLE;
      power_reg <= 0;
      power_valid_reg <= 0;
      temp_power_reg <= 0;
      new_power_reg <= 0;
      tab_ptr_reg <= 0;
      signal_reg <= 0;
    end
  else
    begin
      state_reg <= state_next;
      power_reg <= power_next;
      power_valid_reg <= power_valid_next;
      temp_power_reg <= temp_power_next;
      new_power_reg <= new_power_next;
      tab_ptr_reg <= tab_ptr_next;
      signal_reg <= signal_next;
    end
end

assign next_power = new_power_reg;
assign power_valid = power_valid_reg;

assign scaled_signal = { 1'b0, signal_reg, 10'b0};

assign {power_offset, signal_level} = power_config_table[tab_ptr_reg];

endmodule