`timescale 1 ns / 1 ps

module data_sync
#(
  parameter TDATA_WIDTH = 3,
  parameter SYNC_STAGES = 2
)
(
  input wire aclk,
  input wire aresetn,

  input wire [TDATA_WIDTH-1:0] d,

  output wire [TDATA_WIDTH-1:0] q
);

  integer ii;

  reg [TDATA_WIDTH-1:0] d_sync_arr [SYNC_STAGES:0];

  assign q = d_sync_arr[SYNC_STAGES];

  always @(posedge aclk) begin
    if (!aresetn) begin
      for (ii = 0; ii < SYNC_STAGES + 1; ii = ii + 1) begin
        d_sync_arr[ii] <= 0;
      end
    end
    else begin
      d_sync_arr[0] <= d;
      for (ii = 0; ii < SYNC_STAGES; ii = ii + 1) begin
        d_sync_arr[ii + 1] <= d_sync_arr[ii];
      end
    end
  end
  
endmodule
