`timescale 1 ns / 1 ps

module rtl_timer
(
  input wire aclk,
  input wire aresetn,

  input wire [31:0] timeout_count,
  output wire pulse
);

  reg [31:0] counter_r;
  reg trigger_on_r;


  always @(posedge aclk) begin
    if (!aresetn) begin
      trigger_on_r <= 0;
      counter_r <= 0;
    end
    else begin
      if (counter_r < timeout_count) begin
        counter_r <= counter_r + 1;
        trigger_on_r <= 0;
      end
      else begin
        counter_r <= 0;
        trigger_on_r <= 1;
      end
    end
  end

  pulse_generate #(
    .PWIDTH(8)
  ) pulse_generate_inst (
    .clk(aclk),
    .rst_n(aresetn),
    .g_enable(trigger_on_r),
    .g_output(pulse)
  );
  
endmodule

