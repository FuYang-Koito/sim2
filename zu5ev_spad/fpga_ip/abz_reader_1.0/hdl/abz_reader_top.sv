`timescale 1 ns / 1 ps

module abz_reader_top
    #(parameter bit MODULO_OUTPUT_ENABLED = 1'b0)
    (output logic [31 : 0] within_rev_d,
     output logic within_rev_v,

     output logic [31 : 0] modulo_d,
     output logic modulo_v,

     output logic direction,

     input logic capture,

     input logic a, b, z,

     input wire axi_aclk,
     input wire axi_resetn,
     input wire [5 : 0] axi_awaddr,
     input wire [2 : 0] axi_awprot,
     input wire axi_awvalid,
     output wire axi_awready,
     input wire [31 : 0] axi_wdata,
     input wire [3 : 0] axi_wstrb,
     input wire axi_wvalid,
     output wire axi_wready,
     output wire [1 : 0] axi_bresp,
     output wire axi_bvalid,
     input wire axi_bready,
     input wire [5 : 0] axi_araddr,
     input wire [2 : 0] axi_arprot,
     input wire axi_arvalid,
     output wire axi_arready,
     output wire [31 : 0] axi_rdata,
     output wire [1 : 0] axi_rresp,
     output wire axi_rvalid,
     input wire axi_rready);

  // List of registers that can be written to.  Index, name, and write mask.
`define WRITE_REGISTERS                         \
  `REGISTER(0, CONTROL, 32'h3)                  \
  `REGISTER(1, GLITCH_FILTER_THRESHOLD, 32'h3f) \
  `REGISTER(2, TICKS_PER_REV_4, 32'hfffffffc)   \
  `REGISTER(3, AXIS_OUTPUT_OFFSET, '1)          \
  `REGISTER(4, MODULO_OUTPUT_MODULUS, MODULO_OUTPUT_ENABLED ? 32'h7fffffff : '0)

  wire logic [31 : 0] reg_written[1 << ($bits(axi_awaddr) - 2)];
  logic [31 : 0] reg_toread[1 << ($bits(axi_awaddr) - 2)];
`define REGISTER(index, name, mask)    \
  localparam int REG_``name = (index); \
  assign reg_toread[REG_``name] = reg_written[REG_``name];
  `WRITE_REGISTERS
`undef REGISTER

  // Instantiation of Axi Bus Interface
  abz_reader_axi #(.DATA_WIDTH(32),
                   .ADDR_WIDTH($bits(axi_awaddr)),
                   .WRITE_MASK('{
`define REGISTER(index, name, mask) \
  index:                            \
    (mask),
                     `WRITE_REGISTERS
`undef REGISTER
                     default: '0
                   }))
      abz_reader_axi_inst(.data_written(reg_written),
                          .data_toread(reg_toread),
                          .s_axi_aclk(axi_aclk),
                          .s_axi_resetn(axi_resetn),
                          .s_axi_awaddr(axi_awaddr),
                          .s_axi_awprot(axi_awprot),
                          .s_axi_awvalid(axi_awvalid),
                          .s_axi_awready(axi_awready),
                          .s_axi_wdata(axi_wdata),
                          .s_axi_wstrb(axi_wstrb),
                          .s_axi_wvalid(axi_wvalid),
                          .s_axi_wready(axi_wready),
                          .s_axi_bresp(axi_bresp),
                          .s_axi_bvalid(axi_bvalid),
                          .s_axi_bready(axi_bready),
                          .s_axi_araddr(axi_araddr),
                          .s_axi_arprot(axi_arprot),
                          .s_axi_arvalid(axi_arvalid),
                          .s_axi_arready(axi_arready),
                          .s_axi_rdata(axi_rdata),
                          .s_axi_rresp(axi_rresp),
                          .s_axi_rvalid(axi_rvalid),
                          .s_axi_rready(axi_rready));

  // Register the inputs.
  wire logic a_sync, b_sync, z_sync;
  xpm_cdc_array_single #(.DEST_SYNC_FF(3),
                         .SRC_INPUT_REG(0),
                         .WIDTH(3))
      synchronizer(.src_clk(1'b0),
                   .dest_clk(axi_aclk),
                   .dest_out('{a_sync, b_sync, z_sync}),
                   .src_in('{a, b, z}));

  wire logic reset_counter = !axi_resetn || !reg_written[REG_CONTROL][0];
  wire logic [31 : 0] count_instant, count_instant_without_z, within_rev_raw;
  wire logic count_valid, count_changing;
  wire logic [31 : 0] clocks_between_ticks, clocks_without_ticks;
  abz_counter abz_counter(.reset(reset_counter),
                          .clock(axi_aclk),
                          .glitch_filter_threshold(
                              reg_written[REG_GLITCH_FILTER_THRESHOLD][5 : 0]),
                          .ticks_per_rev_4(reg_written[REG_TICKS_PER_REV_4]),
                          .a(a_sync),
                          .b(b_sync),
                          .z(z_sync),
                          .modulo_output_modulus(
                              reg_written[REG_MODULO_OUTPUT_MODULUS]),
                          .modulo_output_offset(
                              reg_written[REG_AXIS_OUTPUT_OFFSET]),
                          .within_rev(within_rev_raw),
                          .total_modulo(modulo_d),
                          .total(count_instant),
                          .total_without_z(count_instant_without_z),
                          .clocks_between_ticks,
                          .clocks_without_ticks,
                          .valid(count_valid),
                          .changing(count_changing),
                          .direction);

  // Save the previous count for computing speed.
  logic [31 : 0] count_without_z_saved;
  always_ff @(posedge axi_aclk)
    if (reset_counter)
      count_without_z_saved <= '0;
    else if (capture)
      count_without_z_saved <= count_instant_without_z;

  // Capture.
  always_ff @(posedge axi_aclk)
    if (reset_counter)
      reg_toread[5 : 15] <= '{default: '0};
    else if (capture) begin
      // Status.
      reg_toread[5] <= reg_written[REG_CONTROL] | (count_valid << 2);
      // Total count.
      reg_toread[6] <= count_instant;
      // Modulo count.
      reg_toread[7] <= MODULO_OUTPUT_ENABLED ? modulo_d : '0;
      // Ticks since last capture.
      reg_toread[8] <= count_instant_without_z - count_without_z_saved;
      // Total count within revolution without offset added.
      reg_toread[9] <= within_rev_raw;
      reg_toread[10] <= clocks_between_ticks;
      reg_toread[11] <= clocks_without_ticks;
    end

  assign within_rev_d = within_rev_raw + reg_written[REG_AXIS_OUTPUT_OFFSET];
  assign within_rev_v =
             (count_valid || reg_written[REG_CONTROL][1]) && count_changing;
  assign modulo_v = within_rev_v;
endmodule : abz_reader_top
