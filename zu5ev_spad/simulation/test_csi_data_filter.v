`timescale 1ns / 1ps

module test_csi_data_filter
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

  reg mipi_tvalid_r;
  wire mipi_tready;
  reg [47:0] mipi_tdata_r;
  reg mipi_tlast_r;
  reg [9:0] mipi_tdest_r;
  reg mipi_tuser_r;


  wire filter_tvalid;
  reg filter_tready_r;
  wire [47:0] filter_tdata;
  wire filter_tlast;
  wire [9:0] filter_tdest;
  wire filter_tuser;


  integer counter;

  always @(posedge clk) begin
    if (!rst_n) begin
      mipi_tvalid_r <= 0;
      mipi_tdata_r <= 0;
      mipi_tlast_r <= 0;
      mipi_tdest_r <= {6'h30, 4'h0};
      mipi_tuser_r <= 0;
      filter_tready_r <= 0;
      counter <= 0;
    end
    else begin
      mipi_tvalid_r <= 1;
      counter <= counter + 1;

      if (mipi_tvalid_r & mipi_tready) begin
        mipi_tdata_r <= mipi_tdata_r + 1;

        if (counter % 24 == 0) begin
          mipi_tlast_r <= 1;
          mipi_tdest_r[9:4] <= mipi_tdest_r[9:4] + 1;
        end
        else begin
          mipi_tlast_r <= 0;
        end
      end

      if (counter % 3 == 0) begin
        filter_tready_r <= 1;
      end
      else begin
        filter_tready_r <= 1;
      end

    end
  end


  csi_data_filter #(
    .DATA_TYPE(6'h31)
  ) uut (
    .axis_aclk(clk),
    .axis_aresetn(rst_n),

    .s_axis_tvalid(mipi_tvalid_r),
    .s_axis_tready(mipi_tready),
    .s_axis_tdata(mipi_tdata_r),
    .s_axis_tlast(mipi_tlast_r),
    .s_axis_tuser(mipi_tuser_r),
    .s_axis_tdest(mipi_tdest_r),

    .m_axis_tvalid(filter_tvalid),
    .m_axis_tready(filter_tready_r),
    .m_axis_tdata(filter_tdata),
    .m_axis_tlast(filter_tlast),
    .m_axis_tuser(filter_tuser),
    .m_axis_tdest(filter_tdest)
  );

endmodule