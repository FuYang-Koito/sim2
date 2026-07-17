`timescale 1 ns / 1 ps

`define ADDR_WIDTH \
  ($clog2(4 * (CONFIG_CHANNEL_START + CHANNEL_COUNT * CONFIG_CHANNEL_SIZE)))

module pwm_generator_top
    import pwm_generator_register_layout::*;
    #(parameter int unsigned CHANNEL_COUNT = 1,
      parameter int unsigned CAPTURE_CHANNEL_COUNT = 2,
      // By default, the capture inputs and the outputs use IO flip flopss.  The
      // IO flip flops in high density banks in some models only support a clock
      // frequency that is slower than that of regular flip flops.  Disabling
      // this option replaces them with ordinary flip flops.  In that case the
      // granularity of the output pulse width is 1 clock cycle instead of 1/2
      // clock cycle.  The registers for configuring the pulse width and
      // position are still in units of 1/2 clock cycles.  But the hardware will
      // round the number to a multiple of clock cycles.
      parameter bit USE_IO_FF = 1'b1)
    (output logic [CHANNEL_COUNT - 1 : 0] pwm_out,
     // High for 1 clock cycle at the start of the interrupt cycle.
     output logic sync_out,
     // This signal is set high at the start of the interrupt cycle.  It stays
     // high until acknowledged by writing to the register.
     output logic interrupt_periodic,
     // This signal is set high if the reset_on_interrupt_overrun bit is set and
     // an interrupt is not acknowledged by the time the next interrupt cycle
     // starts.  It stays high until the module is disabled by writing to the
     // register.
     output logic interrupt_error,

     input logic [93 : 0] wall_clock,
     input logic [CAPTURE_CHANNEL_COUNT - 1 : 0] capture_bits,

     input logic axi_aclk,
     input logic axi_aresetn,
     input logic [`ADDR_WIDTH - 1 : 0] axi_awaddr,
     input logic [2 : 0] axi_awprot,
     input logic axi_awvalid,
     output logic axi_awready,
     input logic [31 : 0] axi_wdata,
     input logic [3 : 0] axi_wstrb,
     input logic axi_wvalid,
     output logic axi_wready,
     output logic [1 : 0] axi_bresp,
     output logic axi_bvalid,
     input logic axi_bready,
     input logic [`ADDR_WIDTH - 1 : 0] axi_araddr,
     input logic [2 : 0] axi_arprot,
     input logic axi_arvalid,
     output logic axi_arready,
     output logic [31 : 0] axi_rdata,
     output logic [1 : 0] axi_rresp,
     output logic axi_rvalid,
     input logic axi_rready);

  initial
    assert (CAPTURE_CHANNEL_COUNT <= 2)
    else
      $error("Only 2 capture channels are supported.");

  // Connect to the bus.
  wire logic [31 : 0] reg_written[1 << `ADDR_WIDTH - 2],
                      reg_on_write_data[1 << `ADDR_WIDTH - 2];
  wire logic reg_on_read[1 << `ADDR_WIDTH - 2];
  logic [31 : 0] reg_toread[1 << `ADDR_WIDTH - 2],
                 reg_write_mask[1 << `ADDR_WIDTH - 2];
  localparam config_common_t reg_write_mask_common = '{
    bits_reserved_1: '0,
    bits_reserved_0: '0,
    capture_glitch_filter: '{CAPTURE_CHANNEL_COUNT >= 1 ? 'hff : '0,
                             CAPTURE_CHANNEL_COUNT >= 2 ? 'hff : '0},
    default: '1
  };
  // There is a problem in Vivado 2024.1.  Copying directly from the struct to
  // the array results in random data when simulating.
  localparam logic [(CONFIG_COMMON_END + 1 - CONFIG_COMMON_START) * 32 - 1 : 0]
      reg_write_mask_common_packed = {>>{reg_write_mask_common}};
  localparam config_channel_t reg_write_mask_channel =
                                  '{bits_reserved_0: '0, default: '1};
  localparam logic [CONFIG_CHANNEL_USED * 32 - 1 : 0]
      reg_write_mask_channel_packed = {>>{reg_write_mask_channel}};
  always_comb begin : find_write_mask
    reg_write_mask = '{default: '0};
    {>>{reg_write_mask[CONFIG_COMMON_START : CONFIG_COMMON_END]}} =
        reg_write_mask_common_packed;
    for (int unsigned i = 0; i < CHANNEL_COUNT; i++)
      {>>{reg_write_mask[CONFIG_CHANNEL_START + CONFIG_CHANNEL_SIZE * i +:
                         CONFIG_CHANNEL_USED]}} = reg_write_mask_channel_packed;
  end : find_write_mask
  pwm_generator_axi #(.ADDR_WIDTH(`ADDR_WIDTH))
      axi_interface(.data_written(reg_written),
                    .on_write(),
                    .on_read(reg_on_read),
                    .on_write_data(reg_on_write_data),
                    .data_toread(reg_toread),
                    .write_mask(reg_write_mask),
                    .aclk(axi_aclk),
                    .resetn(axi_aresetn),
                    .awaddr(axi_awaddr),
                    .awprot(axi_awprot),
                    .awvalid(axi_awvalid),
                    .awready(axi_awready),
                    .wdata(axi_wdata),
                    .wstrb(axi_wstrb),
                    .wvalid(axi_wvalid),
                    .wready(axi_wready),
                    .bresp(axi_bresp),
                    .bvalid(axi_bvalid),
                    .bready(axi_bready),
                    .araddr(axi_araddr),
                    .arprot(axi_arprot),
                    .arvalid(axi_arvalid),
                    .arready(axi_arready),
                    .rdata(axi_rdata),
                    .rresp(axi_rresp),
                    .rvalid(axi_rvalid),
                    .rready(axi_rready));

  // Control.
  wire logic new_interrupt_cycle, new_short_cycle, enable, sync_selected;
  wire config_common_t config_common;
  wire config_channel_t config_channel[CHANNEL_COUNT];
  wire status_t control_status;
  pwm_generator_control #(.CHANNEL_COUNT(CHANNEL_COUNT))
      control(.new_interrupt_cycle,
              .new_short_cycle,
              .enable,
              .interrupt_periodic,
              .interrupt_error,
              .sync_out,
              .config_common,
              .config_channel,
              .status(control_status),
              .sync_in(sync_selected),
              .acknowledge_interrupt(
                  reg_on_write_data[CONFIG_COMMON_ACTIONS][0]),
              .update_config(reg_on_write_data[CONFIG_COMMON_ACTIONS][1]),
              .config_in(reg_written[0 +: CONFIG_CHANNEL_START +
                                     CHANNEL_COUNT * CONFIG_CHANNEL_SIZE]),
              .clock(axi_aclk),
              .resetn(axi_aresetn));

  // Synchronize.
  wire logic [3 : 0] capture_delayed;
  wire wall_clock_t wall_clock_delayed;
  pwm_generator_generate_sync #(.CAPTURE_CHANNEL_COUNT(CAPTURE_CHANNEL_COUNT),
                                .USE_IO_FF(USE_IO_FF))
      generate_sync(.sync_selected,
                    .bits_events_out(capture_delayed),
                    .wall_clock_out(wall_clock_delayed),
                    .wall_clock_in(wall_clock),
                    .bits_in(capture_bits),
                    .config_common,
                    .clock(axi_aclk),
                    .resetn(enable));

  // Capture.
  wire status_t capture_status;
  pwm_generator_capture
      capture(.status(capture_status),
              .config_common,
              .wall_clock(wall_clock_delayed),
              .capture(capture_delayed),
              .new_cycle(new_interrupt_cycle),
              .acknowledge_interrupt(
                  reg_on_write_data[CONFIG_COMMON_ACTIONS][0]),
              .latch_wall_clock(reg_on_read[STATUS_LATCH_WALL_CLOCK]),
              .enable,
              .clock(axi_aclk),
              .resetn(axi_aresetn));

  // Generate.
  generate
    for (genvar CHANNEL = 0; CHANNEL < CHANNEL_COUNT; CHANNEL++)
    begin : generate_channel
      pwm_generator_generate_pulse #(.USE_IO_FF(USE_IO_FF))
          generate_pulse(.generated(pwm_out[CHANNEL]),
                         .config_this(config_channel[CHANNEL]),
                         .config_linked(
                             config_channel[CHANNEL == 0 ? CHANNEL_COUNT - 1
                                                         : CHANNEL - 1]),
                         .config_common,
                         .new_short_cycle,
                         .new_interrupt_cycle,
                         .clock(axi_aclk),
                         .resetn(enable));
    end : generate_channel
  endgenerate

  // Read back the status.
  task automatic merge_status
      (inout logic [31 : 0] registers[1 << `ADDR_WIDTH - 2],
       input status_t fields);
    // There is a problem with Vivado 2024.1.  Copying directly from to array to
    // the struct results in random data when simulating.
    logic [32 * (STATUS_END - STATUS_START + 1) - 1 : 0] unpacked = {>>
                                                                     {fields}};
    logic [31 : 0] new_registers[1 << `ADDR_WIDTH - 2] = '{default: '0};
    {>>{new_registers[STATUS_START : STATUS_END]}} = unpacked;
    foreach (registers[i])
      registers[i] |= new_registers[i];
  endtask : merge_status
  always_comb begin
    reg_toread = '{default: '0};
    merge_status(reg_toread, capture_status);
    merge_status(reg_toread, control_status);
    merge_status(
        reg_toread,
        '{magic: 32'hbd278505, channel_count: CHANNEL_COUNT, default: '0});
  end
endmodule : pwm_generator_top
