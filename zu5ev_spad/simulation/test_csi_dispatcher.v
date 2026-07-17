`timescale 1ns / 1ps

module test_csi_dispatcher
(
);

  // generate clock
  reg clk, rst_n;

  reg testbench_rst_n;

  always begin
    clk = 1; #2.5;
    clk = 0; #2.5;
  end

  initial begin
    rst_n = 0;
    testbench_rst_n = 0;
    #100;
    rst_n = 1;
    #100;
    testbench_rst_n = 1;
  end


  wire mipi_tready;
  reg mipi_tvalid_r;
  reg [15:0] mipi_data_r;
  reg [9:0] mipi_tdest_r;
  reg mipi_tuser_r;
  reg mipi_tlast_r;

  reg video_tready_r;
  wire video_tvalid;
  wire [15:0] video_tdata;
  wire [9:0] video_tdest;
  wire video_tlast;
  wire video_tuser;

  reg statistic_tready_r;
  wire statistic_tvalid;
  wire [15:0] statistic_tdata;
  wire [9:0] statistic_tdest;
  wire statistic_tlast;
  wire statistic_tuser;

  reg ambient_tready_r;
  wire ambient_tvalid;
  wire [15:0] ambient_tdata;
  wire [9:0] ambient_tdest;
  wire ambient_tlast;
  wire ambient_tuser;

  integer n = 0;
  integer pixel = 100;

  localparam [5:0]
    MIPI_DATA_TYPE_RAW12 = 6'h2C,
    MIPI_DATA_TYPE_USER0 = 6'h30,
    MIPI_DATA_TYPE_USER1 = 6'h31;

  always @(posedge clk) begin
    if (!testbench_rst_n) begin
      mipi_tvalid_r <= 0;
      mipi_data_r <= 0;
      mipi_tdest_r <= {MIPI_DATA_TYPE_USER0, 4'h0};
      mipi_tuser_r <= 0;
      mipi_tlast_r <= 0;

      video_tready_r <= 0;
      statistic_tready_r <= 0;
      ambient_tready_r <= 0;

      n <= 0;
      pixel <= 100;
    end
    else begin
      n <= n + 1;

      if (n % 3 == 0) begin
        video_tready_r <= 1;
      end
      else begin
        video_tready_r <= 0;
      end

      if (n % 2 == 0) begin
        statistic_tready_r <= 1;
      end
      else begin
        statistic_tready_r <= 0;
      end

      if (n % 4 == 0) begin
        ambient_tready_r <= 1;
      end
      else begin
        ambient_tready_r <= 0;
      end


      mipi_tvalid_r <= 1;
      if (mipi_tvalid_r & mipi_tready) begin
        if (pixel == 1) begin
          mipi_tlast_r <= 1;
        end
        else begin
          mipi_tlast_r <= 0;
        end

        mipi_data_r <= mipi_data_r + 1;


        if (pixel == 0) begin
          pixel <= 100;
          
          if (mipi_tdest_r[9:4] == MIPI_DATA_TYPE_RAW12) begin
            mipi_tdest_r <= {MIPI_DATA_TYPE_USER0, 4'h0};
          end
          else if (mipi_tdest_r[9:4] == MIPI_DATA_TYPE_USER0) begin
            mipi_tdest_r <= {MIPI_DATA_TYPE_USER1, 4'h0};
          end
          else begin
            mipi_tdest_r <= {MIPI_DATA_TYPE_RAW12, 4'h0};
          end
        end
        else begin
          pixel <= pixel - 1;
        end
      end
    end
  end
  
  csi_dispatcher #(
    .TDATA_WIDTH(16)
  ) uut (
    .s_axis_mipi_aclk(clk),
    .s_axis_mipi_aresetn(rst_n),

    .m_axis_video_aclk(clk),
    .m_axis_statistics_aclk(clk),
    .m_axis_ambient_aclk(clk),

    .s_axis_mipi_tvalid(mipi_tvalid_r),
    .s_axis_mipi_tready(mipi_tready),
    .s_axis_mipi_tdata(mipi_data_r),
    .s_axis_mipi_tdest(mipi_tdest_r),
    .s_axis_mipi_tlast(mipi_tlast_r),
    .s_axis_mipi_tuser(mipi_tuser_r),

    .m_axis_video_tvalid(video_tvalid),
    .m_axis_video_tready(video_tready_r),
    .m_axis_video_tdata(video_tdata),
    .m_axis_video_tdest(video_tdest),
    .m_axis_video_tlast(video_tlast),
    .m_axis_video_tuser(video_tuser),

    .m_axis_statistics_tvalid(statistic_tvalid),
    .m_axis_statistics_tready(statistic_tready_r),
    .m_axis_statistics_tdata(statistic_tdata),
    .m_axis_statistics_tdest(statistic_tdest),
    .m_axis_statistics_tlast(statistic_tlast),
    .m_axis_statistics_tuser(statistic_tuser),

    .m_axis_ambient_tvalid(ambient_tvalid),
    .m_axis_ambient_tready(ambient_tready_r),
    .m_axis_ambient_tdata(ambient_tdata),
    .m_axis_ambient_tdest(ambient_tdest),
    .m_axis_ambient_tlast(ambient_tlast),
    .m_axis_ambient_tuser(ambient_tuser)
  );

endmodule