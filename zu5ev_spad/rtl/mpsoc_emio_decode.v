
`timescale 1 ns / 1 ps

module mpsoc_emio_deco
(
  input wire clk,
  input wire rst_n,

  output wire csi_trigger,
  output wire ps_system_init_done,
  output wire spad_subsys_volt_en,
  output wire led_o,

  // PS interface
  (* X_INTERFACE_INFO = "xilinx.com:interface:gpio:1.0 EMIO TRI_T" *)
  input wire [31:0] mpsoc_emio_t,
  (* X_INTERFACE_INFO = "xilinx.com:interface:gpio:1.0 EMIO TRI_O" *)
  input wire [31:0] mpsoc_emio_i,
  (* X_INTERFACE_INFO = "xilinx.com:interface:gpio:1.0 EMIO TRI_I" *)
  output wire [31:0] mpsoc_emio_o
);

  reg [31:0] gpio_r;
  assign mpsoc_emio_o = gpio_r;

  always @(posedge clk) begin
    if (!rst_n) begin
      gpio_r <= 0;
    end
    else begin
      gpio_r <= 0;
    end
  end

  assign csi_trigger = mpsoc_emio_i[0];
  assign ps_system_init_done = mpsoc_emio_i[1];
  assign spad_subsys_volt_en = mpsoc_emio_i[2];
  assign led_o = mpsoc_emio_i[3];

endmodule
