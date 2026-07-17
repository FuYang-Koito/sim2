`timescale 1 ns / 1 ps

module abz_reader_axi
    #(parameter int DATA_WIDTH = 32,
      parameter int ADDR_WIDTH = 4,
      parameter logic [DATA_WIDTH - 1 : 0]
          WRITE_MASK[1 << (ADDR_WIDTH - $clog2(DATA_WIDTH / 8))] =
              '{default: '{default: '1}})
    (output logic [DATA_WIDTH - 1 : 0]
         data_written[1 << (ADDR_WIDTH - $clog2(DATA_WIDTH / 8))],
     input logic [DATA_WIDTH - 1 : 0]
         data_toread[1 << (ADDR_WIDTH - $clog2(DATA_WIDTH / 8))],

     // Global Clock Signal
     input wire s_axi_aclk,
     // Global Reset Signal. This Signal is Active LOW
     input wire s_axi_resetn,
     // Write address (issued by master, acceped by Slave)
     input wire [ADDR_WIDTH - 1 : 0] s_axi_awaddr,
     // Write channel Protection type. This signal indicates the
     // privilege and security level of the transaction, and whether
     // the transaction is a data access or an instruction access.
     input wire [2 : 0] s_axi_awprot,
     // Write address valid. This signal indicates that the master signaling
     // valid write address and control information.
     input wire s_axi_awvalid,
     // Write address ready. This signal indicates that the slave is ready
     // to accept an address and associated control signals.
     output wire s_axi_awready,
     // Write data (issued by master, acceped by Slave)
     input wire [DATA_WIDTH - 1 : 0] s_axi_wdata,
     // Write strobes. This signal indicates which byte lanes hold
     // valid data. There is one write strobe bit for each eight
     // bits of the write data bus.
     input wire [(DATA_WIDTH / 8) - 1 : 0] s_axi_wstrb,
     // Write valid. This signal indicates that valid write
     // data and strobes are available.
     input wire s_axi_wvalid,
     // Write ready. This signal indicates that the slave
     // can accept the write data.
     output wire s_axi_wready,
     // Write response. This signal indicates the status
     // of the write transaction.
     output wire [1 : 0] s_axi_bresp,
     // Write response valid. This signal indicates that the channel
     // is signaling a valid write response.
     output wire s_axi_bvalid,
     // Response ready. This signal indicates that the master
     // can accept a write response.
     input wire s_axi_bready,
     // Read address (issued by master, acceped by Slave)
     input wire [ADDR_WIDTH - 1 : 0] s_axi_araddr,
     // Protection type. This signal indicates the privilege
     // and security level of the transaction, and whether the
     // transaction is a data access or an instruction access.
     input wire [2 : 0] s_axi_arprot,
     // Read address valid. This signal indicates that the channel
     // is signaling valid read address and control information.
     input wire s_axi_arvalid,
     // Read address ready. This signal indicates that the slave is
     // ready to accept an address and associated control signals.
     output wire s_axi_arready,
     // Read data (issued by slave)
     output wire [DATA_WIDTH - 1 : 0] s_axi_rdata,
     // Read response. This signal indicates the status of the
     // read transfer.
     output wire [1 : 0] s_axi_rresp,
     // Read valid. This signal indicates that the channel is
     // signaling the required read data.
     output wire s_axi_rvalid,
     // Read ready. This signal indicates that the master can
     // accept the read data and response information.
     input wire s_axi_rready);

  // AXI4LITE signals
  reg [ADDR_WIDTH - 1 : 0] axi_awaddr;
  reg axi_awready;
  reg axi_wready;
  reg [1 : 0] axi_bresp;
  reg axi_bvalid;
  reg [ADDR_WIDTH - 1 : 0] axi_araddr;
  reg axi_arready;
  reg [DATA_WIDTH - 1 : 0] axi_rdata;
  reg [1 : 0] axi_rresp;
  reg axi_rvalid;

  // Word address.
  localparam ADDR_LSB = $clog2(DATA_WIDTH / 8);
  wire slv_reg_rden;
  wire slv_reg_wren;
  reg [DATA_WIDTH - 1 : 0] reg_data_out;
  integer byte_index;
  reg aw_en;

  // I/O Connections assignments

  assign s_axi_awready = axi_awready;
  assign s_axi_wready = axi_wready;
  assign s_axi_bresp = axi_bresp;
  assign s_axi_bvalid = axi_bvalid;
  assign s_axi_arready = axi_arready;
  assign s_axi_rdata = axi_rdata;
  assign s_axi_rresp = axi_rresp;
  assign s_axi_rvalid = axi_rvalid;
  // Implement axi_awready generation
  // axi_awready is asserted for one s_axi_aclk clock cycle when both
  // s_axi_awvalid and s_axi_wvalid are asserted. axi_awready is
  // de-asserted when reset is low.

  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_awready <= 1'b0;
      aw_en <= 1'b1;
    end else begin
      if (~axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en) begin
        // slave is ready to accept write address when
        // there is a valid write address and write data
        // on the write address and data bus. This design
        // expects no outstanding transactions.
        axi_awready <= 1'b1;
        aw_en <= 1'b0;
      end else if (s_axi_bready && axi_bvalid) begin
        aw_en <= 1'b1;
        axi_awready <= 1'b0;
      end else begin
        axi_awready <= 1'b0;
      end
    end
  end

  // Implement axi_awaddr latching
  // This process is used to latch the address when both
  // s_axi_awvalid and s_axi_wvalid are valid.

  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_awaddr <= 0;
    end else begin
      if (~axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en) begin
        // Write Address latching
        axi_awaddr <= s_axi_awaddr;
      end
    end
  end

  // Implement axi_wready generation
  // axi_wready is asserted for one s_axi_aclk clock cycle when both
  // s_axi_awvalid and s_axi_wvalid are asserted. axi_wready is
  // de-asserted when reset is low.

  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_wready <= 1'b0;
    end else begin
      if (~axi_wready && s_axi_wvalid && s_axi_awvalid && aw_en) begin
        // slave is ready to accept write data when
        // there is a valid write address and write data
        // on the write address and data bus. This design
        // expects no outstanding transactions.
        axi_wready <= 1'b1;
      end else begin
        axi_wready <= 1'b0;
      end
    end
  end

  // Implement memory mapped register select and write logic generation
  // The write data is accepted and written to memory mapped registers when
  // axi_awready, s_axi_wvalid, axi_wready and s_axi_wvalid are asserted. Write
  // strobes are used to select byte enables of slave registers while writing.
  // These registers are cleared when reset (active low) is applied.
  // Slave register write enable is asserted when valid address and data are
  // available and the slave is ready to accept the write address and write
  // data.
  assign slv_reg_wren =
             axi_wready && s_axi_wvalid && axi_awready && s_axi_awvalid;

  generate
    for (genvar wordi = 0; wordi < (1 << (ADDR_WIDTH - ADDR_LSB)); wordi++)
    begin : write_word
      for (genvar bytei = 0; bytei < (1 << ADDR_LSB); bytei++)
      begin : write_byte
        always @(posedge s_axi_aclk)
          if (s_axi_resetn == 1'b0)
            data_written[wordi][8 * bytei +: 8] <= '0;
          else if (slv_reg_wren && (axi_awaddr >> ADDR_LSB) == wordi &&
                   s_axi_wstrb[bytei])
            // Vivado cannot simulate concatenating and then indexing as of
            // version 2024.1.
            data_written[wordi][8 * bytei +: 8] <=
                WRITE_MASK[wordi][8 * bytei +: 8] & s_axi_wdata[8 * bytei +: 8];
      end : write_byte
    end : write_word
  endgenerate

  // Implement write response logic generation
  // The write response and response valid signals are asserted by the slave
  // when axi_wready, s_axi_wvalid, axi_wready and s_axi_wvalid are asserted.
  // This marks the acceptance of address and indicates the status of
  // write transaction.

  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_bvalid <= 0;
      axi_bresp <= 2'b0;
    end else begin
      if (axi_awready && s_axi_awvalid && ~axi_bvalid && axi_wready &&
          s_axi_wvalid) begin
        // indicates a valid write response is available
        axi_bvalid <= 1'b1;
        axi_bresp <= 2'b0;  // 'OKAY' response
      end                   // work error responses in future
      else begin
        if (s_axi_bready && axi_bvalid)
        // check if bready is asserted while bvalid is high)
        //(there is a possibility that bready is always asserted high)
        begin
          axi_bvalid <= 1'b0;
        end
      end
    end
  end

  // Implement axi_arready generation
  // axi_arready is asserted for one s_axi_aclk clock cycle when
  // s_axi_arvalid is asserted. axi_awready is
  // de-asserted when reset (active low) is asserted.
  // The read address is also latched when s_axi_arvalid is
  // asserted. axi_araddr is reset to zero on reset assertion.

  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_arready <= 1'b0;
      axi_araddr <= 32'b0;
    end else begin
      if (~axi_arready && s_axi_arvalid) begin
        // indicates that the slave has acceped the valid read address
        axi_arready <= 1'b1;
        // Read address latching
        axi_araddr <= s_axi_araddr;
      end else begin
        axi_arready <= 1'b0;
      end
    end
  end

  // Implement axi_arvalid generation
  // axi_rvalid is asserted for one s_axi_aclk clock cycle when both
  // s_axi_arvalid and axi_arready are asserted. The slave registers
  // data are available on the axi_rdata bus at this instance. The
  // assertion of axi_rvalid marks the validity of read data on the
  // bus and axi_rresp indicates the status of read transaction.axi_rvalid
  // is deasserted on reset (active low). axi_rresp and axi_rdata are
  // cleared to zero on reset (active low).
  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_rvalid <= 0;
      axi_rresp <= 0;
    end else begin
      if (axi_arready && s_axi_arvalid && ~axi_rvalid) begin
        // Valid read data is available at the read data bus
        axi_rvalid <= 1'b1;
        axi_rresp <= 2'b0;  // 'OKAY' response
      end else if (axi_rvalid && s_axi_rready) begin
        // Read data is accepted by the master
        axi_rvalid <= 1'b0;
      end
    end
  end

  // Implement memory mapped register select and read logic generation
  // Slave register read enable is asserted when valid address is available
  // and the slave is ready to accept the read address.
  assign slv_reg_rden = axi_arready & s_axi_arvalid & ~axi_rvalid;
  always_comb begin : read_word
    logic [ADDR_WIDTH - ADDR_LSB - 1 : 0] word_addr;
    word_addr = axi_araddr >> ADDR_LSB;
    reg_data_out = data_toread[word_addr];
  end : read_word

  // Output register or memory read data
  always @(posedge s_axi_aclk) begin
    if (s_axi_resetn == 1'b0) begin
      axi_rdata <= 0;
    end else begin
      // When there is a valid read address (s_axi_arvalid) with
      // acceptance of read address by the slave (axi_arready),
      // output the read dada
      if (slv_reg_rden) begin
        axi_rdata <= reg_data_out;  // register read data
      end
    end
  end
endmodule
