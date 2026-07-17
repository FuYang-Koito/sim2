`timescale 1ns / 1ps
`include "mb101_v1_0_tb_include.svh"

import axi_vip_pkg::*;
import mb101_v1_0_bfm_1_master_0_0_pkg::*;

module mb101_v1_0_tb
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

  `BD_WRAPPER DUT(.ARESETN(reset),
                  .ACLK(clock),
                  .sl(1'b1),
                  .getsens(1'b0));

  mb101_v1_0_bfm_1_master_0_0_mst_t agent;
  xil_axi_resp_t resp;
  bit [63 : 0] read_data;

  initial begin
    agent = new ("master vip agent", DUT.`BD_INST_NAME.master_0.inst.IF);
    agent.vif_proxy.set_dummy_drive_type(XIL_AXI_VIF_DRIVE_NONE);
    agent.start_master();

    wait(reset);

    // Write to the register that sets the frequency and read it back.  We only
    // added this test because the AXI interface is the only part we added
    // ourselves.  After we added this test, we failed to figure out how to get
    // the Vivado simulator recognize the VHDL files.  So even this test never
    // ran.
    agent.AXI4LITE_WRITE_BURST(.addr('he4), .prot(3'h0), .data(64'h90000),
                               .resp(resp));
    assert (resp == XIL_AXI_RESP_OKAY)
    else
      $error("Bad write response %x.", resp);
    agent.AXI4LITE_READ_BURST(.addr('he4), .prot(3'h0), .data(read_data),
                              .resp(resp));
    assert (resp == XIL_AXI_RESP_OKAY)
    else
      $error("Bad read response %x.", resp);
    assert (read_data == 64'h90000)
    else
      $error("Data read back is wrong %x.", read_data);

    #100ns $finish;
  end
endmodule
