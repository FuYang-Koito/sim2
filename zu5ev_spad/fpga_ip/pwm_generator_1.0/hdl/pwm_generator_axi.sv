`timescale 1 ns / 1 ps

`define REGISTER_COUNT (1 << (ADDR_WIDTH - $clog2(DATA_WIDTH / 8)))

module pwm_generator_axi
    #(parameter int unsigned DATA_WIDTH = 32,
      parameter int unsigned ADDR_WIDTH = 4,
      // This bit configures how the writable registers are read back.  When
      // this bit is 1, reading a register that has a write mask that is not 0
      // gives the data previously written.  When this bit is 0, the data_toread
      // signal is used.
      parameter bit READ_BACK_WRITTEN = 1'b1)
    (output logic [DATA_WIDTH - 1 : 0] data_written[`REGISTER_COUNT],
     // These signals are 1 on the first clock cycle when the data_written
     // signals are the new value.
     output logic on_write[`REGISTER_COUNT],
     // These signals are 1 on the same clock cycle the read data come from.
     output logic on_read[`REGISTER_COUNT],
     // These signals are the write data without the mask applied on the first
     // clock cycle when the data_written signals are the new value.  On the
     // other clock cycles, they are 0.
     output logic [DATA_WIDTH - 1 : 0] on_write_data[`REGISTER_COUNT],
     input logic [DATA_WIDTH - 1 : 0] data_toread[`REGISTER_COUNT],
     input logic [DATA_WIDTH - 1 : 0] write_mask[`REGISTER_COUNT],

     // Global Clock Signal
     input logic aclk,
     // Global Reset Signal. This Signal is Active LOW
     input logic resetn,
     // Write address (issued by master, acceped by Slave)
     input logic [ADDR_WIDTH - 1 : 0] awaddr,
     // Write channel Protection type. This signal indicates the privilege and
     // security level of the transaction, and whether the transaction is a data
     // access or an instruction access.
     input logic [2 : 0] awprot,
     // Write address valid. This signal indicates that the master signaling
     // valid write address and control information.
     input logic awvalid,
     // Write address ready. This signal indicates that the slave is ready to
     // accept an address and associated control signals.
     output logic awready,
     // Write data (issued by master, acceped by Slave)
     input logic [DATA_WIDTH - 1 : 0] wdata,
     // Write strobes. This signal indicates which byte lanes hold valid
     // data. There is one write strobe bit for each eight bits of the write
     // data bus.
     input logic [(DATA_WIDTH / 8) - 1 : 0] wstrb,
     // Write valid. This signal indicates that valid write data and strobes are
     // available.
     input logic wvalid,
     // Write ready. This signal indicates that the slave can accept the write
     // data.
     output logic wready,
     // Write response. This signal indicates the status of the write
     // transaction.
     output logic [1 : 0] bresp,
     // Write response valid. This signal indicates that the channel is
     // signaling a valid write response.
     output logic bvalid,
     // Response ready. This signal indicates that the master can accept a write
     // response.
     input logic bready,
     // Read address (issued by master, acceped by Slave)
     input logic [ADDR_WIDTH - 1 : 0] araddr,
     // Protection type. This signal indicates the privilege and security level
     // of the transaction, and whether the transaction is a data access or an
     // instruction access.
     input logic [2 : 0] arprot,
     // Read address valid. This signal indicates that the channel is signaling
     // valid read address and control information.
     input logic arvalid,
     // Read address ready. This signal indicates that the slave is ready to
     // accept an address and associated control signals.
     output logic arready,
     // Read data (issued by slave)
     output logic [DATA_WIDTH - 1 : 0] rdata,
     // Read response. This signal indicates the status of the read transfer.
     output logic [1 : 0] rresp,
     // Read valid. This signal indicates that the channel is signaling the
     // required read data.
     output logic rvalid,
     // Read ready. This signal indicates that the master can accept the read
     // data and response information.
     input logic rready);

  // Decode the address into register and byte within the register.
  localparam int unsigned BYTES_IN_REG = DATA_WIDTH / 8;
  wire logic [ADDR_WIDTH - $clog2(BYTES_IN_REG) - 1 : 0] raddr_reg;
  wire logic [$clog2(BYTES_IN_REG) - 1 : 0] raddr_byte;
  assign {raddr_reg, raddr_byte} = araddr;
  logic [ADDR_WIDTH - $clog2(BYTES_IN_REG) - 1 : 0] waddr_reg;

  // The write request and the write address can come at different times.  They
  // are saved so they can be used together.
  logic write_save_address, write_save_data;
  // Only aligned access is supported.  waddr_good_live means the address from
  // the address input is good.  waddr_good_saved means the address that is
  // saved is good.  write_good is whichever one should be used to generate the
  // response.  Updating the register always uses the saved address.  So it
  // always uses waddr_good_saved.
  wire logic waddr_good_live = awaddr % BYTES_IN_REG == '0;
  logic waddr_good_saved, write_good;
  always_ff @(posedge aclk)
    if (!resetn) begin
      waddr_reg <= '0;
      waddr_good_saved <= 1'b0;
    end else if (write_save_address) begin
      waddr_reg <= awaddr / BYTES_IN_REG;
      waddr_good_saved <= waddr_good_live;
    end
  logic [DATA_WIDTH - 1 : 0] wdata_saved;
  logic [BYTES_IN_REG - 1 : 0] wstrb_saved;
  always_ff @(posedge aclk)
    if (!resetn) begin
      wdata_saved <= '0;
      wstrb_saved <= '0;
    end else if (write_save_data) begin
      wdata_saved <= wdata;
      wstrb_saved <= wstrb;
    end

  // Control when a write happens.
  enum {
    // The ready signals are normally high.  They should be low when reset is
    // active.  Thus the reset and idle states are separate.
    WRITE_RESET,
    WRITE_IDLE,
    WRITE_GOT_ADDRESS,
    WRITE_GOT_DATA,
    WRITE_RESPONSE
  } write_state,
      write_state_next;
  logic write_execute_next, write_execute;
  always_comb begin : control_write
    write_state_next = write_state;
    write_save_address = 1'b0;
    write_save_data = 1'b0;
    write_execute_next = 1'b0;
    write_good = 1'bx;
    unique case (write_state_next)
      WRITE_RESET:
        write_state_next = WRITE_IDLE;
      WRITE_IDLE:
        if (awvalid && wvalid) begin
          write_state_next = WRITE_RESPONSE;
          write_save_address = 1'b1;
          write_save_data = 1'b1;
          write_execute_next = 1'b1;
          write_good = waddr_good_live;
        end else if (awvalid) begin
          write_state_next = WRITE_GOT_ADDRESS;
          write_save_address = 1'b1;
        end else if (wvalid) begin
          write_state_next = WRITE_GOT_DATA;
          write_save_data = 1'b1;
        end
      WRITE_GOT_ADDRESS:
        if (wvalid) begin
          write_state_next = WRITE_RESPONSE;
          write_save_data = 1'b1;
          write_execute_next = 1'b1;
          write_good = waddr_good_saved;
        end
      WRITE_GOT_DATA:
        if (awvalid) begin
          write_state_next = WRITE_RESPONSE;
          write_save_address = 1'b1;
          write_execute_next = 1'b1;
          write_good = waddr_good_live;
        end
      WRITE_RESPONSE:
        if (bready)
          write_state_next = WRITE_IDLE;
    endcase
  end : control_write
  always_ff @(posedge aclk)
    if (!resetn) begin
      write_state <= WRITE_RESET;
      write_execute <= 1'b0;
    end else begin
      write_state <= write_state_next;
      write_execute <= write_execute_next;
    end

  // Respond to the write.
  assign awready = write_state == WRITE_IDLE || write_state == WRITE_GOT_DATA,
         wready = write_state == WRITE_IDLE || write_state == WRITE_GOT_ADDRESS,
         bvalid = write_state == WRITE_RESPONSE;
  always_ff @(posedge aclk)
    if (!resetn)
      bresp <= 2'b10;
    else if (write_execute_next)
      // OKAY or SLVERR.
      bresp <= write_good ? 2'b00 : 2'b10;

  // Save the write data.
  generate
    for (genvar TARGET = 0; TARGET < (1 << ADDR_WIDTH); TARGET++) begin : save
      logic [7 : 0] byte_written;
      always_ff @(posedge aclk)
        if (!resetn)
          byte_written <= '0;
        else if (write_execute && waddr_good_saved &&
                 waddr_reg == TARGET / BYTES_IN_REG &&
                 wstrb_saved[TARGET % BYTES_IN_REG])
          byte_written <= write_mask[TARGET / BYTES_IN_REG]
                                    [8 * (TARGET % BYTES_IN_REG) +: 8] &
                          wdata_saved[8 * (TARGET % BYTES_IN_REG) +: 8];
      assign data_written[TARGET / BYTES_IN_REG]
                         [8 * (TARGET % BYTES_IN_REG) +: 8] = byte_written;
    end : save
  endgenerate

  // Generate the on write signals.
  always_ff @(posedge aclk)
    if (!resetn) begin
      on_write <= '{default: 1'b0};
      on_write_data <= '{default: '0};
    end else begin
      on_write <= '{default: 1'b0};
      on_write_data <= '{default: '0};
      if (write_execute && waddr_good_saved) begin
        on_write[waddr_reg] <= 1'b1;
        foreach (wdata_saved[i])
          on_write_data[waddr_reg][i] <= wstrb_saved[i / 8] && wdata_saved[i];
      end
    end

  // Control when to read.
  enum { READ_RESET, READ_IDLE, READ_RESPONSE } read_state, read_state_next;
  logic read_execute;
  always_comb begin
    read_state_next = read_state;
    read_execute = 1'b0;
    unique case (read_state_next)
      READ_RESET:
        read_state_next = READ_IDLE;
      READ_IDLE:
        if (arvalid) begin
          read_state_next = READ_RESPONSE;
          read_execute = 1'b1;
        end
      READ_RESPONSE:
        if (rready)
          read_state_next = READ_IDLE;
    endcase
  end
  always_ff @(posedge aclk)
    if (!resetn)
      read_state <= READ_RESET;
    else
      read_state <= read_state_next;

  // Generate the read response.
  assign arready = read_state == READ_IDLE,
         rvalid = read_state == READ_RESPONSE;
  // Only aligned access is supported.
  wire logic read_good = raddr_byte == '0;
  always_ff @(posedge aclk)
    if (!resetn) begin
      rdata <= '0;
      rresp <= 2'b10;
    end else if (read_execute) begin
      rdata <= READ_BACK_WRITTEN && write_mask[raddr_reg] != '0
                   ? data_written[raddr_reg]
                   : data_toread[raddr_reg];
      rresp <= read_good ? 2'b00 : 2'b10;
    end

  // Generate the on read signals.
  always_comb begin
    on_read = '{default: 1'b0};
    if (read_execute && read_good) on_read[raddr_reg] = 1'b1;
  end
endmodule
