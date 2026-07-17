`timescale 1 ns / 1 ps

module laser_power_control #(
  parameter integer PIXEL_COUNT = 192,
  parameter integer LASER_ID = 0
)
(
  input wire          clk,
  input wire          reset_n,

  // config
  input wire          auto_enabled,
  input wire [4:0]    fixed_power,

  // strobe signal to start new power calculation
  input wire          calc_new,

  // config LUT table
  input wire        table_we,
  input wire [4:0]  table_waddr,
  input wire [31:0] table_wdata,

  // tx to rx channel mapping mask
  input wire [PIXEL_COUNT-1:0] pixel2laser_mask,
  input wire [4:0]             laser_id,

  // pixel intensity S AXIS
  input wire [7:0]    s_axis_ap_pxl_id,
  input wire [11:0]   s_axis_ap_pxl_intensity,
  input wire          s_axis_ap_pxl_tvalid,

  // next power level
  output wire [4:0]   power_level,
  output wire         power_valid
);

// each bit in this mask is a rx channel - 0: ignored, 1: included
reg [PIXEL_COUNT-1:0] pixel2laser_mask_reg;

always @(posedge clk) begin
  if (!reset_n)
    pixel2laser_mask_reg <= 0;
  else
    if (laser_id == LASER_ID)
      pixel2laser_mask_reg <= pixel2laser_mask;
end

wire pxl_mask_set;

reg [11:0] pxl_data_reg;
reg        pxl_tvalid_reg;

always @(posedge clk) begin
  if (!reset_n)
    begin
      pxl_tvalid_reg <= 0;
      pxl_data_reg <= 0;
    end
  else
    begin
      if (s_axis_ap_pxl_tvalid && pxl_mask_set)
        begin
          pxl_tvalid_reg <= 1'b1;
          pxl_data_reg <= s_axis_ap_pxl_intensity;
        end
      else
        pxl_tvalid_reg <= 1'b0;
    end
end

wire [11:0] top1, top2, top3;
reg  [11:0] max1, max2, max3, max2sum, max3sum;

wire [4:0]  ap_power;
wire        ap_power_valid, top3max_areset_n;
reg  [4:0]  power_reg;

always @(posedge clk) begin
  if (!reset_n)
    begin
      max1 <= 0;
      max2 <= 0;
      max3 <= 0;
    end
  else
    begin
      max1 <= top1;
      max2 <= top2;
      max3 <= top3;
    end
end

always @(posedge clk) begin
  if (!reset_n)
    begin
      max2sum <= 0;
      max3sum <= 0;
    end
  else
    begin
      max2sum <= max1 + max2;
      max3sum <= max2sum + max3;
    end
end

always @(posedge clk) begin
  if (!reset_n)
    begin
      power_reg <= 5;
    end
  else
    begin
      if (auto_enabled) begin
        power_reg <= ap_power_valid ? ap_power : power_reg;
      end else begin
        power_reg <= fixed_power;
      end
    end
end

top_max_values #(
  .WIDTH(12)
) top3_inst (
  .clk(clk),
  .reset_n(top3max_areset_n),
  .value(pxl_data_reg),
  .valid(pxl_tvalid_reg),
  .top1(top1),
  .top2(top2),
  .top3(top3)
);

power_level_calculator #(
  .WIDTH(32)
) pwrcalc_inst (
  .clk(clk),
  .reset_n(reset_n),
  .table_we(table_we),
  .table_waddr(table_waddr),
  .table_wdata(table_wdata),
  .signal(max3sum),
  .signal_valid(calc_new),
  .power(power_reg),
  .next_power(ap_power),
  .power_valid(ap_power_valid)
);

assign top3max_areset_n = reset_n & ~ap_power_valid;

assign pxl_mask_set = pixel2laser_mask_reg[s_axis_ap_pxl_id];

assign power_valid = ap_power_valid;

assign power_level = power_reg;

endmodule

