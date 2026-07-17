
module str_edt_top #(
    parameter IN_FIFO_DWIDTH  = 65,
    parameter OUT_FIFO_DWIDTH = 70
)
(
    input clk,
    input rst_n,

    // Async input FIFO pop interface
    output in_fifo_rd,
    input  in_fifo_empty,
    input  [IN_FIFO_DWIDTH-1:0] in_fifo_rddata,

    // Async output FIFO push interface
    input  out_fifo_full,
    output out_fifo_wr,
    output [OUT_FIFO_DWIDTH-1:0] out_fifo_wrdata,

    // Config interface
    input  [9:0]  cfg_addr,
    input         cfg_wr,
    input         cfg_rd,
    input  [31:0] cfg_wrdata,
    output [31:0] cfg_rddata,

    // Interrupt out
    output        interrupt

);

    // compute operation decoding definitions
    parameter COMP_OP1_TYPE_OP1 = 1'b0;
    parameter COMP_OP1_TYPE_IMM = 1'b1;

    parameter COMP_OP_NOP    = 5'd0;
    parameter COMP_OP_MOV    = 5'd1;
    parameter COMP_OP_ADD32  = 5'd2;
    parameter COMP_OP_SUB32  = 5'd3;
    parameter COMP_OP_VADD32 = 5'd4;
    parameter COMP_OP_VSUB32 = 5'd5;
    parameter COMP_OP_ADD64  = 5'd6;
    parameter COMP_OP_SUB64  = 5'd7;
    parameter COMP_OP_MAX    = 5'd8;
    parameter COMP_OP_MIN    = 5'd9;
    parameter COMP_OP_MUL    = 5'd10;
    parameter COMP_OP_SCLAMP = 5'd11;
    parameter COMP_OP_UCLAMP = 5'd12;
    parameter COMP_OP_SEXT   = 5'd13;
    parameter COMP_OP_UEXT   = 5'd14;
    parameter COMP_OP_LSHIFT = 5'd15;
    parameter COMP_OP_RSHIFT = 5'd16;
    parameter COMP_OP_ARSHIFT= 5'd17;
    parameter COMP_OP_LUT    = 5'd18;
    parameter COMP_OP_STATUS = 5'd19; 
    parameter COMP_OP_UNDEF  = 5'd20;

    // cpu ctrl signals
    wire        cpu_srst;
    wire        pc_start;
    wire        clear_interrupt; 
    wire [6:0]  instruction_tr_idx;

    wire        interrupt_en_illegal;
    wire        interrupt_en_status;
    wire        interrupt_en_tlast;
    wire        pc_nowrap;
    wire        comp_saturate;

    wire [4:0]  swb_tdest0;
    wire [4:0]  swb_tdest1;
    wire [4:0]  swb_tdest2;
    wire [4:0]  swb_tdest3;

    wire        comp_cfg_wr;
    wire [3:0]  comp_cfg_addr;

    // config registers
    wire [43:0] instruction [0:127];
    wire [15:0] shuffle_bank [0:31];
/*
    wire [7:0]  comp_r0_shuffle_sel [0:4*64-1];
    wire [7:0]  comp_r1_shuffle_sel [0:4*64-1];
    wire [7:0]  comp_r2_shuffle_sel [0:4*64-1];
    wire [7:0]  comp_r3_shuffle_sel [0:4*64-1];
    wire [9:0]  out_buf_shuffle_sel [0:8*64-1];
*/
    wire [7:0]  comp_r0_shuffle_sel [0:3][0:63];
    wire [7:0]  comp_r1_shuffle_sel [0:3][0:63];
    wire [7:0]  comp_r2_shuffle_sel [0:3][0:63];
    wire [7:0]  comp_r3_shuffle_sel [0:3][0:63];
    wire [9:0]  out_buf_shuffle_sel [0:7][0:63];

    // compute lut
    wire [7:0] compute_lut [0:255];

    // data registers
    wire [63:0] read_buf;
    wire [63:0] write_buf;
    wire [63:0] comp_r0;
    wire [63:0] comp_r1;
    wire [63:0] comp_r2;
    wire [63:0] comp_r3;
    wire [63:0] comp_r4;
    wire [63:0] comp_r5;
    wire [63:0] comp_r6;
    wire [63:0] comp_r7;
    wire [63:0] comp_rout;

    // read
    wire [3:0]  read_cmd;
    wire        read_ack;
    wire [3:0]  read_bytes;

    // write
    wire [3:0]  write_cmd;
    wire        write_ack;

    // shuffle
    wire        comp_r0_shuffle_en;
    wire        comp_r1_shuffle_en;
    wire        comp_r2_shuffle_en;
    wire        comp_r3_shuffle_en;
    wire        out_buf_shuffle_en;

    wire [1:0]  comp_r0_shuffle_slot;
    wire [1:0]  comp_r1_shuffle_slot;
    wire [1:0]  comp_r2_shuffle_slot;
    wire [1:0]  comp_r3_shuffle_slot;
    wire [2:0]  out_buf_shuffle_slot;

    // compute
    wire [4:0]  comp_opcode;
    wire [3:0]  comp_dst;
    wire [2:0]  comp_op0;
    wire [2:0]  comp_op1;
    wire        comp_op1_type;
    wire[ 6:0]  comp_immediate;


    // Status registers
    wire [6:0]  current_pc;
    wire [6:0]  stored_pc;
    wire        pc_suspend;
    wire        pc_hold_by_read;
    wire        pc_hold_by_write;

    wire        status_result_zero;
    wire        status_result_neg;
    wire        status_general_0;
    wire        status_general_1;
    wire        status_general_2;
    wire        status_interrupt;
    wire        status_tlast_in;
    wire        status_tlast_out;
    wire [1:0]  status_tdest_out;

    // status register self-cleared by jump
    wire        clear_status_result_zero;
    wire        clear_status_result_neg;
    wire        clear_status_general_0;
    wire        clear_status_general_1;
    wire        clear_status_general_2;

    // status signals
    wire [10:0] err_illegal_cmd;
    wire        sts_write_w_tlast;


    // Module instantiations
    cfg_reg #(
        .CFG_AWIDTH(10),
        .CFG_DWIDTH(32)
    ) u_cfg_reg (
        .clk(clk),
        .rst_n(rst_n),
        .cfg_addr(cfg_addr),
        .cfg_wr(cfg_wr),
        .cfg_rd(cfg_rd),
        .cfg_wrdata(cfg_wrdata),
        .cfg_rddata(cfg_rddata),
        .comp_cfg_wr(comp_cfg_wr),
        .comp_cfg_addr(comp_cfg_addr),
        .cpu_srst(cpu_srst),
        .pc_start(pc_start),
        .clear_interrupt(clear_interrupt),
        .instruction_tr_idx(instruction_tr_idx),
        .interrupt_en_illegal(interrupt_en_illegal),
        .interrupt_en_status(interrupt_en_status),
        .interrupt_en_tlast(interrupt_en_tlast),
        .pc_nowrap(pc_nowrap),
        .comp_saturate(comp_saturate),
        .swb_tdest0(swb_tdest0),
        .swb_tdest1(swb_tdest1),
        .swb_tdest2(swb_tdest2),
        .swb_tdest3(swb_tdest3),
        .instruction(instruction),
        .shuffle_bank(shuffle_bank),
        .comp_r0_shuffle_sel(comp_r0_shuffle_sel),
        .comp_r1_shuffle_sel(comp_r1_shuffle_sel),
        .comp_r2_shuffle_sel(comp_r2_shuffle_sel),
        .comp_r3_shuffle_sel(comp_r3_shuffle_sel),
        .out_buf_shuffle_sel(out_buf_shuffle_sel),
        .compute_lut(compute_lut),
        .sts_write_w_tlast(sts_write_w_tlast),
        .err_illegal_cmd(err_illegal_cmd),
        .current_pc(current_pc),
        .stored_pc(stored_pc),
        .pc_suspend(pc_suspend),
        .pc_hold_by_read(pc_hold_by_read),
        .pc_hold_by_write(pc_hold_by_write),
        .status_result_zero(status_result_zero),
        .status_result_neg(status_result_neg),
        .status_general({status_general_2, status_general_1, status_general_0}),
        .status_interrupt(status_interrupt),
        .status_tlast_in(status_tlast_in),
        .status_tlast_out(status_tlast_out),
        .status_tdest_out(status_tdest_out),
        .read_buf(read_buf),
        .write_buf(write_buf),
        .comp_r0(comp_r0),
        .comp_r1(comp_r1),
        .comp_r2(comp_r2),
        .comp_r3(comp_r3),
        .comp_r4(comp_r4),
        .comp_r5(comp_r5),
        .comp_r6(comp_r6),
        .comp_r7(comp_r7),
        .comp_rout(comp_rout),
        .interrupt(interrupt)
    );

    instruction_ctrl #(
        .COMP_OP1_TYPE_OP1(COMP_OP1_TYPE_OP1),
        .COMP_OP1_TYPE_IMM(COMP_OP1_TYPE_IMM),
        .COMP_OP_NOP(COMP_OP_NOP),
        .COMP_OP_MOV(COMP_OP_MOV),
        .COMP_OP_ADD32(COMP_OP_ADD32),
        .COMP_OP_SUB32(COMP_OP_SUB32),
        .COMP_OP_VADD32(COMP_OP_VADD32),
        .COMP_OP_VSUB32(COMP_OP_VSUB32),
        .COMP_OP_ADD64(COMP_OP_ADD64),
        .COMP_OP_SUB64(COMP_OP_SUB64),
        .COMP_OP_MUL(COMP_OP_MUL),
        .COMP_OP_SCLAMP(COMP_OP_SCLAMP),
        .COMP_OP_UCLAMP(COMP_OP_UCLAMP),
        .COMP_OP_SEXT(COMP_OP_SEXT),
        .COMP_OP_UEXT(COMP_OP_UEXT),
        .COMP_OP_LSHIFT(COMP_OP_LSHIFT),
        .COMP_OP_RSHIFT(COMP_OP_RSHIFT),
        .COMP_OP_ARSHIFT(COMP_OP_ARSHIFT),
        .COMP_OP_MAX(COMP_OP_MAX),
        .COMP_OP_MIN(COMP_OP_MIN),
        .COMP_OP_LUT(COMP_OP_LUT),
        .COMP_OP_STATUS(COMP_OP_STATUS),
        .COMP_OP_UNDEF(COMP_OP_UNDEF)
    ) u_instruction_ctrl (
        .clk(clk),
        .rst_n(rst_n),
        .srst(cpu_srst),
        .instruction(instruction),
        .shuffle_bank(shuffle_bank),
        .read_cmd(read_cmd),
        .read_ack(read_ack),
        .write_cmd(write_cmd),
        .write_ack(write_ack),
        .comp_r0_shuffle_en(comp_r0_shuffle_en),
        .comp_r1_shuffle_en(comp_r1_shuffle_en),
        .comp_r2_shuffle_en(comp_r2_shuffle_en),
        .comp_r3_shuffle_en(comp_r3_shuffle_en),
        .out_buf_shuffle_en(out_buf_shuffle_en),
        .comp_r0_shuffle_slot(comp_r0_shuffle_slot),
        .comp_r1_shuffle_slot(comp_r1_shuffle_slot),
        .comp_r2_shuffle_slot(comp_r2_shuffle_slot),
        .comp_r3_shuffle_slot(comp_r3_shuffle_slot),
        .out_buf_shuffle_slot(out_buf_shuffle_slot),
        .comp_opcode(comp_opcode),
        .comp_dst(comp_dst),
        .comp_op0(comp_op0),
        .comp_op1(comp_op1),
        .comp_op1_type(comp_op1_type),
        .comp_immediate(comp_immediate),
        .comp_r0(comp_r0),
        .comp_r1(comp_r1),
        .comp_r2(comp_r2),
        .comp_r3(comp_r3),
        .comp_r4(comp_r4),
        .comp_r5(comp_r5),
        .comp_r6(comp_r6),
        .comp_r7(comp_r7),
        .status_result_zero(status_result_zero),
        .status_result_neg(status_result_neg),
        .status_general_0(status_general_0),
        .status_general_1(status_general_1),
        .status_general_2(status_general_2),
        .status_interrupt(status_interrupt),
        .status_tlast_out(status_tlast_out),
        .clear_status_result_zero(clear_status_result_zero),
        .clear_status_result_neg(clear_status_result_neg),
        .clear_status_general_0(clear_status_general_0),
        .clear_status_general_1(clear_status_general_1),
        .clear_status_general_2(clear_status_general_2),
        .pc_start(pc_start),
        .pc_nowrap(pc_nowrap),
        .instruction_tr_idx(instruction_tr_idx),
        .interrupt_en_status(interrupt_en_status),
        .interrupt_en_illegal(interrupt_en_illegal),
        .pc(current_pc),
        .stored_pc(stored_pc),
        .pc_suspend(pc_suspend),
        .pc_hold_by_read(pc_hold_by_read),
        .pc_hold_by_write(pc_hold_by_write),
        .err_illegal_cmd(err_illegal_cmd),
        .sts_write_w_tlast(sts_write_w_tlast)
    );

    stream_in_ctrl #(
        .IN_FIFO_DWIDTH(IN_FIFO_DWIDTH)
    ) u_stream_in_ctrl (
        .clk(clk),
        .rst_n(rst_n),
        .srst(cpu_srst),
        .in_fifo_rd(in_fifo_rd),
        .in_fifo_empty(in_fifo_empty),
        .in_fifo_rddata(in_fifo_rddata),
        .read_cmd(read_cmd),
        .read_ack(read_ack),
        .read_tlast(status_tlast_in),
        .read_bytes(read_bytes),
        .read_buf(read_buf)
    );

    stream_out_ctrl #(
        .OUT_FIFO_DWIDTH(OUT_FIFO_DWIDTH)
    ) u_stream_out_ctrl (
        .clk(clk),
        .rst_n(rst_n),
        .srst(cpu_srst),
        .write_cmd(write_cmd),
        .write_buf(write_buf),
        .write_tlast(status_tlast_out),
        .write_tdest(status_tdest_out),
        .write_ack(write_ack),
        .swb_tdest0(swb_tdest0),
        .swb_tdest1(swb_tdest1),
        .swb_tdest2(swb_tdest2),
        .swb_tdest3(swb_tdest3),
        .out_fifo_full(out_fifo_full),
        .out_fifo_wr(out_fifo_wr),
        .out_fifo_wrdata(out_fifo_wrdata)
    );

    compute #(
        .COMP_OP1_TYPE_OP1(COMP_OP1_TYPE_OP1),
        .COMP_OP1_TYPE_IMM(COMP_OP1_TYPE_IMM),
        .COMP_OP_NOP(COMP_OP_NOP),
        .COMP_OP_MOV(COMP_OP_MOV),
        .COMP_OP_ADD32(COMP_OP_ADD32),
        .COMP_OP_SUB32(COMP_OP_SUB32),
        .COMP_OP_VADD32(COMP_OP_VADD32),
        .COMP_OP_VSUB32(COMP_OP_VSUB32),
        .COMP_OP_ADD64(COMP_OP_ADD64),
        .COMP_OP_SUB64(COMP_OP_SUB64),
        .COMP_OP_MUL(COMP_OP_MUL),
        .COMP_OP_SCLAMP(COMP_OP_SCLAMP),
        .COMP_OP_UCLAMP(COMP_OP_UCLAMP),
        .COMP_OP_SEXT(COMP_OP_SEXT),
        .COMP_OP_UEXT(COMP_OP_UEXT),
        .COMP_OP_LSHIFT(COMP_OP_LSHIFT),
        .COMP_OP_RSHIFT(COMP_OP_RSHIFT),
        .COMP_OP_ARSHIFT(COMP_OP_ARSHIFT),
        .COMP_OP_MAX(COMP_OP_MAX),
        .COMP_OP_MIN(COMP_OP_MIN),
        .COMP_OP_LUT(COMP_OP_LUT),
        .COMP_OP_STATUS(COMP_OP_STATUS),
        .COMP_OP_UNDEF(COMP_OP_UNDEF)
    ) u_compute (
        .clk(clk),
        .rst_n(rst_n),
        .srst(cpu_srst),
        .comp_r0_shuffle_en(comp_r0_shuffle_en),
        .comp_r1_shuffle_en(comp_r1_shuffle_en),
        .comp_r2_shuffle_en(comp_r2_shuffle_en),
        .comp_r3_shuffle_en(comp_r3_shuffle_en),
        .comp_r0_shuffle_slot(comp_r0_shuffle_slot),
        .comp_r1_shuffle_slot(comp_r1_shuffle_slot),
        .comp_r2_shuffle_slot(comp_r2_shuffle_slot),
        .comp_r3_shuffle_slot(comp_r3_shuffle_slot),
        .comp_r0_shuffle_sel(comp_r0_shuffle_sel),
        .comp_r1_shuffle_sel(comp_r1_shuffle_sel),
        .comp_r2_shuffle_sel(comp_r2_shuffle_sel),
        .comp_r3_shuffle_sel(comp_r3_shuffle_sel),
        .compute_lut(compute_lut),
        .read_buf(read_buf),
        .read_counter(read_bytes),
        .opcode(comp_opcode),
        .dst(comp_dst),
        .op0(comp_op0),
        .op1(comp_op1),
        .op1_type(comp_op1_type),
        .immediate(comp_immediate),
        .comp_cfg_wr(comp_cfg_wr),
        .comp_cfg_addr(comp_cfg_addr),
        .comp_cfg_wdata(cfg_wrdata),
        .clear_interrupt(clear_interrupt),
        .comp_saturate(comp_saturate),
        .clear_status_result_zero(clear_status_result_zero),
        .clear_status_result_neg(clear_status_result_neg),
        .clear_status_general_0(clear_status_general_0),
        .clear_status_general_1(clear_status_general_1),
        .clear_status_general_2(clear_status_general_2),
        .comp_r0(comp_r0),
        .comp_r1(comp_r1),
        .comp_r2(comp_r2),
        .comp_r3(comp_r3),
        .comp_r4(comp_r4),
        .comp_r5(comp_r5),
        .comp_r6(comp_r6),
        .comp_r7(comp_r7),
        .comp_rout(comp_rout),
        .status_result_zero(status_result_zero),
        .status_result_neg(status_result_neg),
        .status_general_0(status_general_0),
        .status_general_1(status_general_1),
        .status_general_2(status_general_2),
        .status_interrupt(status_interrupt),
        .status_tlast_out(status_tlast_out),
        .status_tdest_out(status_tdest_out)
    );


    out_buf_shuffle u_out_buf_shuffle (
        .clk(clk),
        .rst_n(rst_n),
        .srst(cpu_srst),
        .shuffle_en(out_buf_shuffle_en),
        .shuffle_slot(out_buf_shuffle_slot),
        .shuffle_sel(out_buf_shuffle_sel),
        .read_buf(read_buf),
        .comp_r0(comp_r0),
        .comp_r1(comp_r1),
        .comp_r2(comp_r2),
        .comp_r3(comp_r3),
        .comp_rout(comp_rout),
        .write_buf(write_buf)
    );


endmodule
