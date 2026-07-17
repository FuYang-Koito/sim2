`timescale 1 ns / 1 ps

module trg_fsm
#(
  parameter CHARGE_SLOT_WAIT_CYCLE = 140 + 3,
  parameter POST_CHARGE_SLOT_WAIT_CYCLE = 40,
  parameter TRG_O_WIDTH = 26,
  parameter MAX_TRG_PULSE_COUNT = 24
)
(
  input wire aclk,
  input wire aresetn,

  input wire  s_sync,
  input wire  trg_i,
  input wire  enc_dir,

  input wire  [7:0] max_charging_time,

  input wire [4:0] power_level,
  input wire [4:0] probing_power_level,

  // main beam charging table bram write port A
  input wire          blkmem_wea,
  input wire [8 : 0]  blkmem_addra,
  input wire [31 : 0] blkmem_dina,

  // probe beam charging table bram write port A
  input wire          ref_blkmem_wea,
  input wire [3:0]    ref_blkmem_addra,
  input wire [31:0]   ref_blkmem_dina,

  input wire          mask,                 /// laser on/off
  input wire          ssync_select,         /// probe/main select

  input wire          single_laser_ena,
  input wire          laser_col_sel,

  input wire [4:0]    main_trigger_count,
  input wire [4:0]    main_ref_trigger_count,

  input wire [4:0]    probe_trigger_count,
  input wire [4:0]    probe_ref_trigger_count,

  output wire trg_o,

  /// M AXIS for charging value transfer
  output wire        m_axis_tvalid,
  input  wire        m_axis_tready,
  output wire [15:0] m_axis_tdata
);

  localparam PULSE_COUNT_WIDTH = $clog2(MAX_TRG_PULSE_COUNT);
  localparam [9:0] MAX_CHARGING_CYCLES = CHARGE_SLOT_WAIT_CYCLE + POST_CHARGE_SLOT_WAIT_CYCLE;

  reg [9:0] max_charging_time_reg;

  initial begin
    max_charging_time_reg = MAX_CHARGING_CYCLES;
  end

  always @(posedge aclk) begin
    if (aresetn == 0)
      max_charging_time_reg <= MAX_CHARGING_CYCLES;
    else
      if (max_charging_time > MAX_CHARGING_CYCLES)
        max_charging_time_reg <= max_charging_time;
  end

  reg trg_i_r;
  reg s_sync_r;

  wire ssync_en;
  wire trg_i_en;

  always @(posedge aclk) begin
    if (aresetn == 0) begin
      trg_i_r <= 0;
      s_sync_r <= 0;
    end else begin
      trg_i_r <= trg_i;
      s_sync_r <= s_sync;
    end
  end

  assign ssync_en = ~s_sync_r & s_sync;
  assign trg_i_en = ~trg_i_r & trg_i;

  reg [PULSE_COUNT_WIDTH-1:0] charge_pulse_index_r, charge_pulse_index_next;

  wire [9:0]  blkmem_addrb;
  wire [15:0] blkmem_doutb;

  wire [3:0]  ref_blkmem_addrb;
  wire [31:0] ref_blkmem_doutb;
  wire [1:0]  ref_blkmem_data_sel;
  reg  [15:0] ref_blkmem_data;

  reg m_axis_tvalid_r, m_axis_tvalid_next;
  reg [15:0] m_axis_tdata_r, m_axis_tdata_next;

  reg ref_charging_r, ref_charging_next;

  reg [9:0] wait_counter_r, wait_counter_next;

  reg [4:0] power_level_reg, power_level_next;
  reg [4:0] trigger_count_reg, trigger_count_next;
  reg [4:0] ref_trigger_count_reg, ref_trigger_count_next;
  reg [4:0] power_rail_reg, power_rail_next;

  reg trg_o_valid_r, trg_o_valid_next;

  reg ssync_select_reg, ssync_select_next;
  reg laser_col_sel_reg, laser_col_sel_next;

  localparam [1:0]
    S_IDLE = 0,
    S_REF = 1,
    S_ACT = 2,
    S_WAIT_CHARGE = 3;

  reg [1:0] state_r, state_next;

  always @* begin
    state_next = S_IDLE;

    m_axis_tvalid_next = m_axis_tvalid_r & ~m_axis_tready;
    m_axis_tdata_next = m_axis_tdata_r;
    wait_counter_next = wait_counter_r - 1;
    trg_o_valid_next = 0;
    ref_charging_next = ref_charging_r;

    trigger_count_next = trigger_count_reg;
    ref_trigger_count_next = ref_trigger_count_reg;
    charge_pulse_index_next = charge_pulse_index_r;

    power_rail_next = power_rail_reg;
    power_level_next = power_level_reg;

    ssync_select_next = ssync_select_reg;

    laser_col_sel_next = laser_col_sel_reg;

    case (state_r)
      S_IDLE: begin

        if (ssync_en) begin
          charge_pulse_index_next = 0;
          ssync_select_next = ssync_select;
          
          if (single_laser_ena) begin
            power_rail_next = laser_col_sel ? 16 : 0;
          end else begin
            // Select which table to use
            if ((!enc_dir && ssync_select) || (enc_dir && !ssync_select)) begin
              power_rail_next = 0;
              laser_col_sel_next = 0;
            end else begin
              power_rail_next = 16;
              laser_col_sel_next = 1;
            end
          end

          if (ssync_select) begin
            power_level_next = power_level;
            ref_trigger_count_next = main_ref_trigger_count;
            trigger_count_next = main_trigger_count;
          end else begin
            power_level_next = probing_power_level;
            ref_trigger_count_next = probe_ref_trigger_count;
            trigger_count_next = probe_trigger_count;
          end

          state_next = S_REF;
        end else begin
          state_next = S_IDLE;
        end
      end

      S_REF: begin
        if (charge_pulse_index_r < ref_trigger_count_reg)
          begin
            if (trg_i_en) begin
              charge_pulse_index_next = charge_pulse_index_r + 1;            
              m_axis_tvalid_next = mask;
              m_axis_tdata_next = ref_blkmem_data;
              ref_charging_next = 1;
              wait_counter_next = max_charging_time_reg;
              state_next = S_WAIT_CHARGE;
            end else begin
              state_next = S_REF;
            end
          end
        else
          begin
            charge_pulse_index_next = 0;
            state_next = S_ACT; // ref is done, do active area triggers next
          end
      end

      S_WAIT_CHARGE: begin
        state_next = S_WAIT_CHARGE;

        if (wait_counter_r == 0) begin
          trg_o_valid_next = 1;
          state_next = ref_charging_r ? S_REF : S_ACT;
        end
      end

      S_ACT: begin
        if (charge_pulse_index_r < trigger_count_reg)
          begin
            if (trg_i_en) begin
              charge_pulse_index_next = charge_pulse_index_r + 1;            
              m_axis_tvalid_next = mask;
              m_axis_tdata_next = blkmem_doutb;
              ref_charging_next = 0;
              power_rail_next = power_rail_reg + 1;
              wait_counter_next = max_charging_time_reg;
              state_next = S_WAIT_CHARGE;
            end else begin
              state_next = S_ACT;
            end
          end
        else
          begin
            state_next = S_IDLE;
          end
      end

      default: ;
    endcase
  end

  always @(posedge aclk) begin
    if (!aresetn) begin
      state_r <= S_IDLE;
      m_axis_tvalid_r <= 0;
      m_axis_tdata_r <= 0;
      wait_counter_r <= 0;
      trg_o_valid_r <= 0;
      charge_pulse_index_r <= 0;
      ref_charging_r <= 1;
      ssync_select_reg <= 0;
      power_level_reg <= 0;
      trigger_count_reg <= 16;
      ref_trigger_count_reg <= 16;
      power_rail_reg <= 0;
      laser_col_sel_reg <= 0;
    end
    else begin
      state_r <= state_next;
      m_axis_tvalid_r <= m_axis_tvalid_next;
      m_axis_tdata_r <= m_axis_tdata_next;
      wait_counter_r <= wait_counter_next;
      trg_o_valid_r <= trg_o_valid_next;
      charge_pulse_index_r <= charge_pulse_index_next;
      ref_charging_r <= ref_charging_next;
      ssync_select_reg <= ssync_select_next;
      power_level_reg <= power_level_next;
      trigger_count_reg <= trigger_count_next;
      ref_trigger_count_reg <= ref_trigger_count_next;
      power_rail_reg <= power_rail_next;
      laser_col_sel_reg <= laser_col_sel_next;
    end
  end

  charge_table_blkmem charging_table (
    .clka(aclk),
    .wea(blkmem_wea),
    .addra(blkmem_addra),
    .dina(blkmem_dina),
    .clkb(aclk),
    .addrb(blkmem_addrb),
    .doutb(blkmem_doutb)
  );

  ref_charge_table_blkmem ref_chg_table_inst (
    .clka(aclk),
    .wea(ref_blkmem_wea),
    .addra(ref_blkmem_addra),
    .dina(ref_blkmem_dina),
    .clkb(aclk),
    .addrb(ref_blkmem_addrb),
    .doutb(ref_blkmem_doutb)
  );

  assign blkmem_addrb = {power_level_reg, power_rail_reg};

  assign ref_blkmem_addrb    = power_level_reg[4:1];
  assign ref_blkmem_data_sel = {laser_col_sel_reg, power_level_reg[0]};

  always @(*) begin
    case (ref_blkmem_data_sel)
      2'b00: ref_blkmem_data = {8'h0, ref_blkmem_doutb[7:0]};
      2'b10: ref_blkmem_data = {8'h0, ref_blkmem_doutb[15:8]};
      2'b01: ref_blkmem_data = {8'h0, ref_blkmem_doutb[23:16]};
      2'b11: ref_blkmem_data = {8'h0, ref_blkmem_doutb[31:24]};
    endcase
  end

  assign m_axis_tvalid = m_axis_tvalid_r;
  assign m_axis_tdata = m_axis_tdata_r;

  pulse_generate #(
    .PWIDTH(TRG_O_WIDTH)
  ) trg_o_inst (
    .clk(aclk),
    .rst_n(aresetn),
    .g_enable(trg_o_valid_r),
    .g_output(trg_o)
  );

endmodule