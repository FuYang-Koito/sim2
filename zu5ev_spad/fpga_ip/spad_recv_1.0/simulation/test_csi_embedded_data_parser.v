
`timescale 1 ns / 1 ps

module test_csi_embedded_data_parser
(
);

  // generate clock
  reg clk, rst_n;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  initial begin
    rst_n = 0;
    #100;
    rst_n = 1;
  end

  genvar jj;
  integer ii;

  wire [31:0] config_word [43:0];
  wire [32*44-1:0] config_wires;

generate
  for (jj = 0; jj < 44; jj = jj + 1) begin
    assign config_word[jj] = config_wires[32*jj +: 32];
  end
endgenerate


  reg ebd_tvalid_r;
  wire ebd_tready;
  reg [7:0] ebd_tdata_r [7:0];
  wire [63:0] ebd_tdata_wire;
  reg ebd_tlast_r;

generate
  for (jj = 0; jj < 8; jj = jj + 1) begin
    assign ebd_tdata_wire[8*jj +: 8] = ebd_tdata_r[jj];
  end
endgenerate

  always @(posedge clk) begin
    if (!rst_n) begin
      ebd_tvalid_r <= 0;
      ebd_tlast_r <= 0;
      for (ii = 0; ii < 8; ii = ii + 1) begin
        ebd_tdata_r[ii] <= ii;
      end
    end
    else begin
      ebd_tvalid_r <= 1;

      if (ebd_tvalid_r & ebd_tready) begin
        for (ii = 0; ii < 8; ii = ii + 1) begin
          ebd_tdata_r[ii] <= ebd_tdata_r[ii] + 8;
        end
      end
    end
  end

  csi_embedded_data_parser #(
    .EBD_MAX_SIZE(174)
  ) csi_embedded_data_parser_inst (
    .axis_aclk(clk),
    .axis_aresetn(rst_n),

    .s_axis_tvalid(ebd_tvalid_r),
    .s_axis_tready(ebd_tready),
    .s_axis_tdata(ebd_tdata_wire),
    .s_axis_tlast(ebd_tlast_r),

    .register_data(config_wires)
  );
  
endmodule