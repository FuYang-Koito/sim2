
`timescale 1 ns / 1 ps

module test_csi_ambient_data_parser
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

  wire                               m_axis_ambi_tvalid;
  reg                                m_axis_ambi_tready_r;
  wire [31:0]                        m_axis_ambi_tdata;
  wire                               m_axis_ambi_tlast;


  reg mipi_tvalid_r;
  wire mipi_tready;
  wire [47:0] mipi_tdata_array [3:0];
  reg [1:0] mipi_data_sel_r;
  wire [47:0] mipi_tdata = mipi_tdata_array[mipi_data_sel_r];

  assign mipi_tdata_array[0] = {12'h003, 12'h002, 12'h001, 12'h000};
  assign mipi_tdata_array[1] = {12'h007, 12'h006, 12'h005, 12'h004};
  assign mipi_tdata_array[2] = {12'h00B, 12'h00A, 12'h009, 12'h008};
  assign mipi_tdata_array[3] = {12'h00F, 12'h00E, 12'h00D, 12'h00C};

  reg mipi_tlast_r;

  integer counter;

  always @(posedge clk) begin
    if (!rst_n) begin
      mipi_tvalid_r <= 0;
      mipi_data_sel_r <= 0;
      mipi_tlast_r <= 0;
      counter <= 0;
      m_axis_ambi_tready_r <= 0;
    end
    else begin
      mipi_tvalid_r <= 1;
      m_axis_ambi_tready_r <= 1;
      
      if (mipi_tvalid_r & mipi_tready) begin
        mipi_data_sel_r <= (mipi_data_sel_r + 1) % 3;
        counter <= counter + 1;
        if ((counter + 1) % 2 == 0) begin
          mipi_tlast_r <= 1;
        end
        else begin
          mipi_tlast_r <= 0;
        end
      end
    end
  end

  csi_ambient_data_parser #(
    .PIXEL_PER_CLOCK(4)
  ) csi_ambient_data_parser_inst (
    .axis_aclk(clk),
    .axis_aresetn(rst_n),

    .s_axis_tvalid(mipi_tvalid_r),
    .s_axis_tready(mipi_tready),
    .s_axis_tdata(mipi_tdata),
    .s_axis_tlast(mipi_tlast_r),

    .m_axis_tvalid(m_axis_ambi_tvalid),
    .m_axis_tready(m_axis_ambi_tready_r),
    .m_axis_tdata(m_axis_ambi_tdata),
    .m_axis_tlast(m_axis_ambi_tlast)
  );

endmodule
