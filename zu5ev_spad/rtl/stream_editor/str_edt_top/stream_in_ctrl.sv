// Stream Editor input control (Instruction: READ)
// Read by Bytes supported by 16-byte staging buffer

// Functional Description:
// read_cmd: 4 bits (in instruction code), indicates number of bytes to read from input buffer.
// 1) If not zero, up to 8 bytes data are read from input buffer to input buffer register. 
// 2) If the data read includes the last byte of TLAST packet, set TLASTIN bit of status register,
//    and skip the bytes beyond TLAST, fill input buffer reg with 0 for the skipped bytes. 
//    An internal register records the num of bytes read;
// 3) If the 4 bit value > 8 and < 15, the behavior is undefined. 
// 4) If input buffer has less data than required and no tlast, the whole instruction waits until there are sufficient data in input buffer.
//

module stream_in_ctrl #(
    parameter IN_FIFO_DWIDTH  = 65
)
(
    input clk,
    input rst_n,
    input srst,

    // Async input FIFO pop interface
    output        in_fifo_rd,
    input         in_fifo_empty,
    input  [IN_FIFO_DWIDTH-1:0] in_fifo_rddata,

    // Stream Editor read interface
    input  [3:0]      read_cmd,
    output            read_ack,
    output reg        read_tlast,
    output reg [3:0]  read_bytes,
    output reg [63:0] read_buf

);
    // increasing staging buffer size to eliminate bubbles introduced by read
    localparam STAGING_BUF_SIZE = 5'd24;

    // read_cmd
    reg        read_req;
    reg  [3:0] read_req_bytes;

    // data registers
    reg  [8*STAGING_BUF_SIZE-1:0] staging_data_buf;
    reg  [STAGING_BUF_SIZE-1:0] staging_tlast_buf;

    // position calculation registers and signals
    reg  [4:0] staging_space_bytes;
    reg  [3:0] read_num_of_bytes;

    wire [7:0] staging_space_bits;
    wire [6:0] read_num_of_bits;

    reg        next_tlast;
    reg  [3:0] tlast_pos;
    reg  [5:0] padding0_bits;


    // 1. read_cmd decode
    always @ (*) begin
        if (read_cmd == 4'd0) begin
            read_req = 1'b0;
            read_req_bytes = 4'd0;
        end
        else if (read_cmd <= 4'd8) begin
            read_req = 1'b1;
            read_req_bytes = read_cmd;
        end
        else begin // cmd not used
            read_req = 1'b0;
            read_req_bytes = 4'd0;
        end
    end


    // 2. Stream Editor read logic
    // read when occupied staging_buf >= actual read_num_of_bytes
    assign read_ack = read_req && ((STAGING_BUF_SIZE - staging_space_bytes) >= read_num_of_bytes);

    // decode tlast position of the next 8 bytes to read
    always @ (*) begin
        case(staging_tlast_buf[7:0])
            8'b00000001: tlast_pos = 4'd1;
            8'b00000010: tlast_pos = 4'd2;
            8'b00000100: tlast_pos = 4'd3;
            8'b00001000: tlast_pos = 4'd4;
            8'b00010000: tlast_pos = 4'd5;
            8'b00100000: tlast_pos = 4'd6;
            8'b01000000: tlast_pos = 4'd7;
            8'b10000000: tlast_pos = 4'd8;
            default:     tlast_pos = 4'd0;
        endcase
    end

    // calculate actual read_num_of_bytes and next_tlast based on req_bytes and tlast position
    // the following logic based on the determined behavior: tlast_pos <= occupied staging_buf
    always @ (*) begin
        if (tlast_pos == 4'd0 || tlast_pos > read_req_bytes) begin
            read_num_of_bytes = read_req_bytes;
            next_tlast = 1'b0;
            padding0_bits = 6'd0;
        end
        else begin
            read_num_of_bytes = tlast_pos;
            next_tlast = 1'b1;
            padding0_bits = 6'((read_req_bytes - tlast_pos) << 3);
        end
    end

    assign staging_space_bits = staging_space_bytes << 3;
    assign read_num_of_bits = read_num_of_bytes << 3;


    // 3. AXI FIFO pop logic
    // FIFO pop when staging_space_bytes >= 8
    // TODO: Need to stop in_fifo read by configuration in any case?
    assign in_fifo_rd = (staging_space_bytes >= 8) && (!in_fifo_empty);


    // 4. Register updates
    // staging_buf updates based on FIFO pop and Stream Editor read
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            staging_space_bytes <= STAGING_BUF_SIZE;
            staging_data_buf <= {8*STAGING_BUF_SIZE{1'b0}};
            staging_tlast_buf <= {STAGING_BUF_SIZE{1'b0}};
        end
        else if (srst) begin
            staging_space_bytes <= STAGING_BUF_SIZE;
            staging_data_buf <= {8*STAGING_BUF_SIZE{1'b0}};
            staging_tlast_buf <= {STAGING_BUF_SIZE{1'b0}};
        end
        else begin
            if (in_fifo_rd && read_ack) begin
                staging_space_bytes <= staging_space_bytes - 5'd8 + read_num_of_bytes;
                staging_data_buf <= (8*STAGING_BUF_SIZE)'({in_fifo_rddata[63:0], (staging_data_buf << staging_space_bits)} >> (staging_space_bits + read_num_of_bits));
                staging_tlast_buf <= (STAGING_BUF_SIZE)'({in_fifo_rddata[IN_FIFO_DWIDTH-1], 7'b0, (staging_tlast_buf << staging_space_bytes)} >> (staging_space_bytes + read_num_of_bytes));
            end
            else if (in_fifo_rd) begin
                staging_space_bytes <= staging_space_bytes - 5'd8;
                staging_data_buf <= (8*STAGING_BUF_SIZE)'({in_fifo_rddata[63:0], (staging_data_buf << staging_space_bits)} >> staging_space_bits);
                staging_tlast_buf <= (STAGING_BUF_SIZE)'({in_fifo_rddata[IN_FIFO_DWIDTH-1], 7'b0, (staging_tlast_buf << staging_space_bytes)} >> staging_space_bytes);
            end
            else if (read_ack) begin
                staging_space_bytes <= staging_space_bytes + read_num_of_bytes;
                staging_data_buf <= staging_data_buf >> read_num_of_bits;
                staging_tlast_buf <= staging_tlast_buf >> read_num_of_bytes;
            end
        end
    end

    // read_buf updates based on Stream Editor read
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            read_tlast <= 1'b0;
            read_bytes <= 4'b0;
            read_buf <= 64'b0;
        end
        else if (srst) begin
            read_tlast <= 1'b0;
            read_bytes <= 4'b0;
            read_buf <= 64'b0;
        end
        else begin
            if (read_ack) begin
                read_tlast <= next_tlast;
                read_bytes <= read_num_of_bytes;
                read_buf <= (64'({staging_data_buf, read_buf} >> read_num_of_bits)) >> padding0_bits;
            end
        end
    end


endmodule
