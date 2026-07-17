module dac_spi_master
#(
  parameter WIDTH = 24
)
(
    input wire clk,
    input wire rst_n,

    input wire s_axis_tvalid,
    input wire [WIDTH-1:0] s_axis_tdata,
    output wire s_axis_tready,

    output wire spi_cs_n,
    output wire spi_sdi,
    output wire spi_sck
);

    reg input_cmd_valid, cmd_ready;
    reg [WIDTH-1:0] input_cmd, ltc_cmd_reg;

    reg mosi_s0;

    wire cmd_valid, ltc_cmd_request;
    wire [WIDTH-1:0] cmd_data;
    reg transmitting;

    reg [4:0] bit_cnt;

    reg spi_cs_n_r, spi_sck_r;

    assign spi_cs_n = spi_cs_n_r;
    assign spi_sck = spi_sck_r;
    assign spi_sdi = mosi_s0;

    initial begin
        spi_cs_n_r = 1'b1;
        spi_sck_r = 1'b0;
        cmd_ready = 1'b1;
        transmitting = 0;
    end

    assign ltc_cmd_request = cmd_ready & cmd_valid;

    wire slowclock;
    wire [2:0] p1_slowcount;
    reg [2:0] slowcount;

    // slowclock is a 1Mhz pulse signal
    assign slowclock = slowcount == 3;
    assign p1_slowcount = ({3{(transmitting && !slowclock)}} & (slowcount + 1));

    always @(posedge clk)
    begin
        if (!rst_n)
            slowcount <= 0;
        else
            slowcount <= p1_slowcount;
    end

    // -- command dequeue logic
    always @(posedge clk) begin
        if (!rst_n) begin
            spi_cs_n_r <= 1;
            spi_sck_r <= 0;
            transmitting <= 0;
            bit_cnt <= 0;
            cmd_ready <= 0;
            ltc_cmd_reg <= 0;
        end
        else if (ltc_cmd_request) begin // -- SPI bus is idle and new command coming in
            spi_cs_n_r <= 1'b0;
            spi_sck_r <= 1'b0;
            transmitting <= 1;
            bit_cnt <= 5'd0;
            cmd_ready <= 1'b0;
            ltc_cmd_reg <= cmd_data;
        end
        else if (transmitting) begin // -- SPI active: CSn signal is low
            if (slowclock) begin
                if (spi_sck_r ^ 1)
                  begin
                    mosi_s0 <= ltc_cmd_reg[WIDTH-1];
                    ltc_cmd_reg <= {ltc_cmd_reg[WIDTH-2:0], 1'b0};
                  end

                if (spi_sck_r)
                    bit_cnt <= bit_cnt + 1;

                if (bit_cnt == WIDTH) begin
                    transmitting <= 0;
                    cmd_ready <= 1;
                    spi_cs_n_r <= 1;
                end
                else
                    spi_sck_r <= ~spi_sck_r;
            end
        end else begin
            mosi_s0 <= 0;
            cmd_ready <= 1;
        end
    end

    ltc_command_fifo #(
      .ADDR_WIDTH(4),
      .WIDTH(WIDTH)
    ) ltc_command_fifo_inst (
      .clk(clk),
      .rst(!rst_n),
      .input_data_valid(s_axis_tvalid),
      .input_data_ready(s_axis_tready),
      .input_ltc_command(s_axis_tdata),
      .output_data_ready(cmd_ready),
      .output_data_valid(cmd_valid),
      .output_ltc_command(cmd_data)
    );

endmodule
