// Stream Editor output control (Instruction: WRITE)
// Write by Bytes supported by 16-byte staging buffer

// Functional Description:
// write_cmd: 4 bits (in instruction code), indicates number of bytes to write to output buffer.
// 1) If not zero, up to 8 bytes data are written from output register to output buffer. 
// 2) If tlastout bit of status register is set, the output AXI packet is signaled with tlast and padding 0 if needed.
// 3) If the 4 bit value > 8 and < 15, the behavior is undefined. 

module stream_out_ctrl #(
    parameter OUT_FIFO_DWIDTH = 70
)
(
    input clk,
    input rst_n,
    input srst,

    // Stream Editor write interface
    input  [3:0]  write_cmd,
    input  [63:0] write_buf,
    input         write_tlast,
    input  [1:0]  write_tdest, // TODO: support write_tdest
    output        write_ack,

    // tdest configuration
    input  [4:0]  swb_tdest0,
    input  [4:0]  swb_tdest1,
    input  [4:0]  swb_tdest2,
    input  [4:0]  swb_tdest3,

    // Async output FIFO push interface
    input  out_fifo_full,
    output out_fifo_wr, // TODO: registered out_fifo_wr may cause "wr when full" problem in this Async FIFO
    output [OUT_FIFO_DWIDTH-1:0] out_fifo_wrdata

);

    localparam STAGING_BUF_SIZE = 5'd16;

    // write_cmd
    reg         write_req;
    reg  [3:0]  write_req_bytes;
    wire [6:0]  write_req_bits;

    // write_ack and fifo_push operation per tdest channel
    wire [3:0]  chnl_write_ack;
    wire [3:0]  chnl_push_valid;
    wire [3:0]  chnl_push_ready;
    wire [64:0] chnl_push_data [0:3];

    wire        push_valid;
    wire        push_ready;
    wire [OUT_FIFO_DWIDTH-1:0] push_data;

    // registered fifo push
    reg  push_r;
    reg  [OUT_FIFO_DWIDTH-1:0] push_data_r;


    // 1. write_cmd and write_ack
    always @ (*) begin
        if (write_cmd == 4'd0) begin
            write_req = 1'b0;
            write_req_bytes = 4'd0;
        end
        else if (write_cmd <= 4'd8) begin
            write_req = 1'b1;
            write_req_bytes = write_cmd;
        end
        else begin // cmd not used
            write_req = 1'b0;
            write_req_bytes = 4'd0;
        end
    end
    assign write_req_bits = write_req_bytes << 3;
    assign write_ack = |chnl_write_ack;


    // 2. Staging buffer updates based on write and fifo push
    //    Separate control for each tdest 
    genvar i;
    generate
        for (i = 0; i < 4; i++) begin: tdest_chnl

            // local registers and signals
            // stage buffer
            reg  [8*STAGING_BUF_SIZE-1:0] staging_data_buf; // valid data MSB aligned
            reg  [STAGING_BUF_SIZE-1:0] staging_tlast_buf;

            wire [8*STAGING_BUF_SIZE-1:0] shifted_data_buf; // valid data LSB aligned
            wire [STAGING_BUF_SIZE-1:0] shifted_tlast_buf;

            // position calculation registers and signals
            reg  [4:0]  staging_space_bytes;
            wire [7:0]  staging_space_bits;

            reg  [3:0]  tlast_pos;
            reg  [63:0] out_data_mask;
            reg         next_tlast;

            reg  [3:0]  push_num_of_bytes;
            wire [6:0]  push_num_of_bits;


            // 1) write req and ack
            // write when staging_buf's space >= write_req_bytes
            assign chnl_write_ack[i] = write_req && (i == write_tdest) && (staging_space_bytes >= 5'(write_req_bytes));

            // 2) AXI fifo push req
            // FIFO push when occupied staging_buf >= push_num_of_bytes
            assign chnl_push_valid[i] = ((STAGING_BUF_SIZE - staging_space_bytes) >= push_num_of_bytes);

            // decode tlast position of the next 8 bytes to push to AXI FIFO
            assign shifted_data_buf = staging_data_buf >> staging_space_bits;
            assign shifted_tlast_buf = staging_tlast_buf >> staging_space_bytes;

            always @ (*) begin
                casez(shifted_tlast_buf[7:0])
                    8'b???????1: tlast_pos = 4'd1;
                    8'b??????10: tlast_pos = 4'd2;
                    8'b?????100: tlast_pos = 4'd3;
                    8'b????1000: tlast_pos = 4'd4;
                    8'b???10000: tlast_pos = 4'd5;
                    8'b??100000: tlast_pos = 4'd6;
                    8'b?1000000: tlast_pos = 4'd7;
                    8'b10000000: tlast_pos = 4'd8;
                    default:     tlast_pos = 4'd0;
                endcase
            end

            // calculate next push_num_of_bytes and next_tlast based on tlast position
            // the following logic based on the determined behavior: tlast_pos <= occupied staging_buf
            always @ (*) begin
                if (tlast_pos == 4'd0) begin
                    push_num_of_bytes = 4'd8;
                    next_tlast = 1'b0;
                    out_data_mask = {64{1'b1}};
                end
                else begin
                    push_num_of_bytes = tlast_pos;
                    next_tlast = 1'b1;
                    out_data_mask = {64{1'b1}} >> ((4'd8 - tlast_pos) << 3);
                end
            end
            assign chnl_push_data[i] = {next_tlast, shifted_data_buf[63:0] & out_data_mask};

            assign staging_space_bits = staging_space_bytes << 3;
            assign push_num_of_bits = push_num_of_bytes << 3;

            // 3) register update
            // staging_buf updates based on stream editor write and FIFO push
            always @ (posedge clk, negedge rst_n) begin
                if (!rst_n) begin
                    staging_data_buf <= 128'b0;
                    staging_tlast_buf <= 16'b0;
                end
                else if (srst) begin
                    staging_data_buf <= 128'b0;
                    staging_tlast_buf <= 16'b0;
                end
                else begin
                    if (chnl_write_ack[i]) begin
                        staging_data_buf <= 128'({write_buf, staging_data_buf} >> write_req_bits);
                        staging_tlast_buf <= {write_tlast, 15'b0} | (staging_tlast_buf >> write_req_bytes);
                    end
                end
            end

            // staging_buf space updates
            always @ (posedge clk, negedge rst_n) begin
                if (!rst_n) begin
                    staging_space_bytes <= STAGING_BUF_SIZE;
                end
                else if (srst) begin
                    staging_space_bytes <= STAGING_BUF_SIZE;
                end
                else begin
                    if (chnl_push_valid[i] && chnl_push_ready[i] && chnl_write_ack[i])
                        staging_space_bytes <= staging_space_bytes + push_num_of_bytes - write_req_bytes;
                    else if (chnl_push_valid[i] && chnl_push_ready[i])
                        staging_space_bytes <= staging_space_bytes + push_num_of_bytes;
                    else if (chnl_write_ack[i]) 
                        staging_space_bytes <= staging_space_bytes - write_req_bytes;
                end
            end
        end
    endgenerate


    // 3. Output AXI FIFO push 
    // Round-robin FIFO push from 4 tdest channel
    data_rr_4to1 #(
        .DATA_WIDTH(70)
    ) u_data_rr_4to1 (
        .clk(clk),
        .rstn(rst_n),
        .in_0_ready(chnl_push_ready[0]),
        .in_0_valid(chnl_push_valid[0]),
        .in_0_data({swb_tdest0, chnl_push_data[0]}),
        .in_1_ready(chnl_push_ready[1]),
        .in_1_valid(chnl_push_valid[1]),
        .in_1_data({swb_tdest1, chnl_push_data[1]}),
        .in_2_ready(chnl_push_ready[2]),
        .in_2_valid(chnl_push_valid[2]),
        .in_2_data({swb_tdest2, chnl_push_data[2]}),
        .in_3_ready(chnl_push_ready[3]),
        .in_3_valid(chnl_push_valid[3]),
        .in_3_data({swb_tdest3, chnl_push_data[3]}),
        .out_ready(push_ready),
        .out_valid(push_valid),
        .out_data(push_data)
    );
    assign push_ready = !out_fifo_full && push_valid;

    // register out_fifo control

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            push_r <= 1'b0;
            push_data_r <= 0;
        end
        else if (srst) begin
            push_r <= 1'b0;
            push_data_r <= 0;
        end
        else begin
            if (push_valid && push_ready) begin
                push_r <= 1'b1;
                push_data_r <= push_data;
            end
            else if (push_r && !out_fifo_full) begin
                push_r <= 1'b0;
            end
        end
    end

    assign out_fifo_wr = push_r && !out_fifo_full;
    assign out_fifo_wrdata = push_data_r;

    //assign out_fifo_wr = push_valid && push_ready;
    //assign out_fifo_wrdata = push_data;


endmodule
