
module ref_charge_table_blkmem
(
  // Port A
  input wire        clka,
  input wire        wea,
  input wire [3:0]  addra,
  input wire [31:0] dina,

  // Port B
  input  wire        clkb,
  input  wire [3:0]  addrb,
  output wire [31:0] doutb
);

xpm_memory_sdpram #(
  .ADDR_WIDTH_A(4),
  .ADDR_WIDTH_B(4),
  .AUTO_SLEEP_TIME(0),
  .BYTE_WRITE_WIDTH_A(32),
  .CASCADE_HEIGHT(0),
  .CLOCKING_MODE("common_clock"),
  .ECC_MODE("no_ecc"),
  .MEMORY_INIT_FILE("none"),
  .MEMORY_INIT_PARAM("0"),
  .MEMORY_OPTIMIZATION("true"),
  .MEMORY_PRIMITIVE("distributed"),
  .MEMORY_SIZE(512),
  .MESSAGE_CONTROL(0),
  .READ_DATA_WIDTH_B(32),
  .READ_LATENCY_B(2),
  .READ_RESET_VALUE_B("0"),
  .RST_MODE_A("SYNC"),
  .RST_MODE_B("SYNC"),
  .SIM_ASSERT_CHK(0),
  .USE_EMBEDDED_CONSTRAINT(0),
  .USE_MEM_INIT(1),
  .USE_MEM_INIT_MMI(0),
  .WAKEUP_TIME("disable_sleep"),
  .WRITE_DATA_WIDTH_A(32),
  .WRITE_MODE_B("read_first"),
  .WRITE_PROTECT(1)
) dpbram_inst (
  .dbiterrb(),
  .sbiterrb(),
  .doutb(doutb),
  .addra(addra),
  .addrb(addrb),
  .clka(clka),
  .clkb(clkb),
  .dina(dina),
  .ena(1),
  .enb(1),
  .injectdbiterra(0),
  .injectsbiterra(0),
  .regceb(1),
  .rstb(0),
  .sleep(0),
  .wea(wea)
);

endmodule