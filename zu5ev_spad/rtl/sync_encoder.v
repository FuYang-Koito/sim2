// This file is responsible for moving the encoder reading to the other clock
// domain.

`default_nettype none

module sync_encoder
    (output wire [31 : 0] dest_position,
     output wire dest_direction,
     input wire [31 : 0] src_position,
     input wire src_direction,
     input wire dest_clk, src_clk, src_resetn);
  wire src_rcv;
  reg src_send;
  reg [32 : 0] data_sampled;
  always @(posedge src_clk)
    if (!src_resetn) begin
      src_send <= 1'b0;
      data_sampled <= 0;
    end else if (data_sampled != {src_direction, src_position} && !src_send &&
                 !src_rcv) begin
      src_send <= 1'b1;
      data_sampled <= {src_direction, src_position};
    end else if (src_send && src_rcv)
      src_send <= 1'b0;

  xpm_cdc_handshake #(.DEST_EXT_HSK(0),
                      .DEST_SYNC_FF(2),
                      .SIM_ASSERT_CHK(1),
                      .SRC_SYNC_FF(2),
                      .WIDTH(33))
      sync(.dest_ack(1'b0),
           .dest_clk(dest_clk),
           .dest_out({dest_direction, dest_position}),
           .dest_req(),
           .src_clk(src_clk),
           .src_in(data_sampled),
           .src_rcv(src_rcv),
           .src_send(src_send));
endmodule
