`timescale 1ns / 1ps
`include "abz_reader_tb_include.svh"

import axi_vip_pkg::*;
import abz_reader_bfm_1_master_0_0_pkg::*;

module abz_reader_tb
    ();
  bit clock = 1'b1;
  bit reset;
  initial begin
    reset <= 1'b0;
    #200ns;
    reset <= 1'b1;
    repeat (5) @(negedge clock)
      ;
  end
  always
    #2.5 clock <= ~clock;

  logic z_raw = 1'b0, capture = 1'b0;
  `BD_WRAPPER DUT(.ARESETN(reset),
                  .ACLK(clock),
                  .capture,
                  .a(1'b0),
                  .b(1'b0),
                  .z(z_raw));

  abz_reader_bfm_1_master_0_0_mst_t agent;
  xil_axi_resp_t resp;
  bit [63 : 0] read_data;

  task test_z_glitch
      (int unsigned pulse_length,
       bit expected);
    repeat (16) @(posedge clock)
      ;
    z_raw <= 1'b1;
    repeat (pulse_length) @(posedge clock)
      ;
    z_raw <= 1'b0;
    repeat (16) @(posedge clock)
      ;
    capture <= 1'b1;
    @(posedge clock) capture <= 1'b0;
    repeat(16) @(posedge clock);
    agent.AXI4LITE_READ_BURST(.addr('h14), .prot(3'h0), .data(read_data),
                              .resp(resp));
    assert (read_data[2] == expected)
    else
      $error("Glitch filtering does not work.");
  endtask : test_z_glitch

  initial begin
    agent = new ("master vip agent", DUT.`BD_INST_NAME.master_0.inst.IF);
    agent.vif_proxy.set_dummy_drive_type(XIL_AXI_VIF_DRIVE_NONE);
    agent.start_master();

    wait(reset);

    // Glitch filter threshold.
    agent.AXI4LITE_WRITE_BURST(.addr('h4), .prot(3'h0), .data(64'h8),
                               .resp(resp));
    // Enable.
    agent.AXI4LITE_WRITE_BURST(.addr('h0), .prot(3'h0), .data(64'h1),
                               .resp(resp));

    test_z_glitch(8, 1'b0);
    test_z_glitch(9, 1'b1);

    #100ns $finish;
  end
endmodule
