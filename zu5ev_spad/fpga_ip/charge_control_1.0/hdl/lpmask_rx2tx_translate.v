
module lpmask_rx2tx_translate #(
  parameter integer LASER_COUNT = 24
) (
  input wire         clk,
  input wire         reset_n,
  input wire         enable,
  // input wire         s_sync,
  input  wire         saxis_tvalid,
  output wire         saxis_tready,
  input wire [191:0]  saxis_tdata,

  input wire          tx2rxm_wea,
  input wire [7 : 0]  tx2rxm_addra,
  input wire [31 : 0] tx2rxm_dina,

  output wire [4:0]   laser_id,
  output wire [191:0] pixel2laser_mask,

  // output wire                   s_sync_relay,
  output wire [LASER_COUNT-1:0] tx_lpmask
);

reg [4:0] laser_id_reg;

reg saxis_tready_reg;

wire [4:0]    tx2rxm_addrb;
wire [255:0]  tx2rxm_doutb;
wire [191:0]  tx2rx_mask;
reg  [191:0]  rx_lpmask_reg;

reg enable_s0;

wire p2lmask_reload;

always @(posedge clk) begin
  if (reset_n == 0)
    enable_s0 <= 0;
  else
    enable_s0 <= enable;
end

always @(posedge clk) begin
  if (reset_n == 0)
    begin
      saxis_tready_reg <= 1;
      laser_id_reg <= LASER_COUNT;
    end
  else
    begin
      if (laser_id_reg < LASER_COUNT)
        begin
          saxis_tready_reg <= 0;
          laser_id_reg <= laser_id_reg + 1;
        end
      else if ((saxis_tready_reg && saxis_tvalid) || p2lmask_reload)
        begin
          laser_id_reg <= 0;
          saxis_tready_reg <= 0;
        end
      else
        begin
          laser_id_reg <= laser_id_reg;
          saxis_tready_reg <= 1;
        end
    end
end

always @(posedge clk) begin
  if (reset_n == 0) begin
    rx_lpmask_reg <= 0;
  end else begin
    if (saxis_tready && saxis_tvalid)
      rx_lpmask_reg <= saxis_tdata;
  end
end

// Read latency is 2 cycles
// This is to compensate for the delay and align on the `doutb` & `addrb`
reg [4:0] laser_id_s0, laser_id_s1;

always @(posedge clk) begin
  if (reset_n == 0)
    begin
      laser_id_s0 <= LASER_COUNT;
      laser_id_s1 <= LASER_COUNT;
    end
  else
    begin
      laser_id_s0 <= laser_id_reg;
      laser_id_s1 <= laser_id_s0;
    end
end

reg [LASER_COUNT-1:0] tx_lpmask_reg, staging_tx_lpmask_reg;

always @(posedge clk) begin
  if (reset_n == 0)
    begin
      staging_tx_lpmask_reg <= 0;
      tx_lpmask_reg <= 0;
    end
  else
    begin
      if (laser_id_s0 < LASER_COUNT)
        begin
          staging_tx_lpmask_reg[laser_id_s0] <= |(tx2rx_mask & rx_lpmask_reg);
        end
      else
        begin
          tx_lpmask_reg <= enable ? staging_tx_lpmask_reg : 0;
        end
    end
end

tx2rxm_mem tx2rxm_inst (
  // Port A
  .clka(clk),
  .wea(tx2rxm_wea),
  .addra(tx2rxm_addra),
  .dina(tx2rxm_dina),
  // Port B
  .clkb(clk),
  .addrb(tx2rxm_addrb),
  .doutb(tx2rxm_doutb)
);

assign tx2rxm_addrb = laser_id_reg;

assign saxis_tready = saxis_tready_reg;

assign tx_lpmask = tx_lpmask_reg;

assign tx2rx_mask = tx2rxm_doutb[191:0];

assign laser_id = laser_id_s0;

assign pixel2laser_mask = tx2rx_mask;

assign p2lmask_reload = ~enable_s0 & enable;

endmodule