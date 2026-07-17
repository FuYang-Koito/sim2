// PC control and instruction distribution

// instruction
//   |43 34|33 30|29 26|25   20|19    0|
//   |jump |write|read |shuffle|compute|

// compute
//   |19  15|14 11|10 8|7      |6      0|
//   |opcode|dest |op0 |op1type|op1/#imm|

// jump
//   |43     41|40  34|
//   |condition|offset|

module instruction_ctrl
(
    input clk,
    input rst_n,
    input srst,

    // instruction registers
    input  [43:0] instruction [0:127],
    input  [15:0] shuffle_bank [0:31],

    // instruction-decoded commands
    // read
    output [3:0] read_cmd,
    input        read_ack,

    // write
    output [3:0] write_cmd,
    input        write_ack,

    // shuffle
    output       comp_r0_shuffle_en,
    output       comp_r1_shuffle_en,
    output       comp_r2_shuffle_en,
    output       comp_r3_shuffle_en,
    output       out_buf_shuffle_en,

    output [1:0] comp_r0_shuffle_slot,
    output [1:0] comp_r1_shuffle_slot,
    output [1:0] comp_r2_shuffle_slot,
    output [1:0] comp_r3_shuffle_slot,
    output [2:0] out_buf_shuffle_slot,

    // compute
    output [4:0] comp_opcode,
    output [3:0] comp_dst,
    output [2:0] comp_op0,
    output [2:0] comp_op1,
    output       comp_op1_type,
    output [6:0] comp_immediate,

    // compute registers - for exception handling
    input  [63:0] comp_r0,
    input  [63:0] comp_r1,
    input  [63:0] comp_r2,
    input  [63:0] comp_r3,
    input  [63:0] comp_r4,
    input  [63:0] comp_r5,
    input  [63:0] comp_r6,
    input  [63:0] comp_r7,

    // jump-related status register
    input        status_result_zero,
    input        status_result_neg,
    input        status_general_0,
    input        status_general_1,
    input        status_general_2,
    input        status_interrupt,
    input        status_tlast_out,

    // clear status register if jump happens (pure comb logic)
    output reg   clear_status_result_zero,
    output reg   clear_status_result_neg,
    output reg   clear_status_general_0,
    output reg   clear_status_general_1,
    output reg   clear_status_general_2,

    // configuration
    input        pc_start,
    input        pc_nowrap, // pc automatically stops at the last instruction (rst required to restart)

    input  [6:0] instruction_tr_idx, // instruction turn-around index
    input        interrupt_en_status,
    input        interrupt_en_illegal,

    // pc status
    output reg [6:0]  pc,
    output reg [6:0]  stored_pc,

    output reg        pc_suspend,
    output reg        pc_hold_by_read,
    output reg        pc_hold_by_write,

    // error status and write_w_tlast (not registered)
    output     [10:0] err_illegal_cmd,
    output            sts_write_w_tlast
    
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
    parameter COMP_OP_MUL    = 5'd8;
    parameter COMP_OP_SCLAMP = 5'd9;
    parameter COMP_OP_UCLAMP = 5'd10;
    parameter COMP_OP_SEXT   = 5'd11;
    parameter COMP_OP_UEXT   = 5'd12;
    parameter COMP_OP_LSHIFT = 5'd13;
    parameter COMP_OP_RSHIFT = 5'd14;
    parameter COMP_OP_ARSHIFT= 5'd15;
    parameter COMP_OP_MAX    = 5'd16;
    parameter COMP_OP_MIN    = 5'd17;
    parameter COMP_OP_LUT    = 5'd18;
    parameter COMP_OP_STATUS = 5'd19; 
    parameter COMP_OP_UNDEF  = 5'd20;


    // Instruction-decoded commands
    wire [3:0] read;
    wire [3:0] write;
    wire [5:0] shuffle;
    wire [4:0] shuffle_bank_sel;
    wire [4:0] comp_code;
    wire [2:0] jump_condition;
    wire [6:0] jump_offset;

    // jump signals
    reg  [6:0] next_pc;
    reg  [6:0] next_stored_pc;

    wire [6:0] next_pc_by_jump;
    wire [6:0] next_pc_by_inc;
    wire [6:0] next_pc_by_store;

    // Illegal (undefined) command judgement signals
    wire illegal_read;
    wire illegal_write;
    wire illegal_shuffle;
    wire illegal_compute;
    wire illegal_jump;
    wire illegal_comp_code;
    wire illegal_comp_dst;
    wire illegal_comp_op0;
    wire illegal_comp_op1;
    wire illegal_comp_imm_value;
    wire illegal_comp_op1_value;
    reg  [63:0] comp_op1_reg;
    
    // status flags
    wire instruction_valid;
    wire pc_running;

    reg pc_hold_by_last_instr;

    // Instruction Decoding
    assign read = instruction[pc][29:26];
    assign write = instruction[pc][33:30];
    assign shuffle = instruction[pc][25:20];

    assign comp_code = instruction[pc][19:15];
    assign comp_dst = instruction[pc][14:11];
    assign comp_op0 = instruction[pc][10:8];
    assign comp_op1 = instruction[pc][2:0];
    assign comp_op1_type = instruction[pc][7];
    assign comp_immediate = instruction[pc][6:0];

    assign jump_condition = instruction[pc][43:41];
    assign jump_offset = instruction[pc][40:34];

    // Exception handling (Illegal commands and OPs)
    // All instruction exception will error out no matter whether operation condition meets or not
    // for example: illegal jump offset, illegal compute dst/op0/op1/imm_value
    assign err_illegal_cmd = {illegal_comp_op1_value, illegal_comp_imm_value, illegal_comp_op1, illegal_comp_op0, illegal_comp_dst, illegal_comp_code, 
                              illegal_jump, illegal_shuffle, illegal_compute, illegal_write, illegal_read};

    assign illegal_read = (read > 4'd8);
    assign illegal_write = (write > 4'd8);
    assign illegal_shuffle = (shuffle > 6'd32);
    assign illegal_jump = ((pc + jump_offset + 1'b1) > instruction_tr_idx);

    assign illegal_compute = illegal_comp_code || illegal_comp_dst || illegal_comp_op0 || illegal_comp_op1
                             || illegal_comp_imm_value || illegal_comp_op1_value;

    assign illegal_comp_code = (comp_code >= COMP_OP_UNDEF);
    assign illegal_comp_dst = (comp_dst > 4'd8) || ((comp_code == COMP_OP_STATUS) && (comp_dst == 4'd6)); 
    assign illegal_comp_op0 = (comp_code == COMP_OP_MOV) && (comp_op0 > 3'd1);
    assign illegal_comp_op1 = ((comp_op1_type == COMP_OP1_TYPE_OP1) && (comp_immediate[6:3] != 4'b0)) || ((comp_code == COMP_OP_STATUS) && (comp_op1_type == COMP_OP1_TYPE_OP1));

    // illegal compute values
    assign illegal_comp_imm_value = (comp_op1_type == COMP_OP1_TYPE_IMM) &&
                                   (((comp_code == COMP_OP_SCLAMP || comp_code == COMP_OP_UCLAMP) && ((comp_immediate == 7'd0) || (comp_immediate > 7'd32))) || // included comp_immediate < 7'd0
                                    ((comp_code == COMP_OP_SEXT || comp_code == COMP_OP_UEXT) && (comp_immediate < 7'd1 || comp_immediate > 7'd32)) ||
                                    ((comp_code == COMP_OP_LSHIFT || comp_code == COMP_OP_RSHIFT || comp_code == COMP_OP_ARSHIFT) && (comp_immediate[6] == 1'b1)) ||
                                    ((comp_code == COMP_OP_STATUS) && (((comp_dst != 4'd8) && (comp_immediate[6:1] != 6'd0)) || (comp_immediate > 7'd3)))); // meet SWB AXI Tdest range


    assign illegal_comp_op1_value = (comp_op1_type == COMP_OP1_TYPE_OP1) &&
                                   (((comp_code == COMP_OP_SCLAMP) && ($signed(comp_op1_reg[31:0]) > $signed(comp_op1_reg[63:32]))) ||
                                    ((comp_code == COMP_OP_UCLAMP) && (comp_op1_reg[31:0] > comp_op1_reg[63:32])) ||
                                    ((comp_code == COMP_OP_SEXT || comp_code == COMP_OP_UEXT) && (comp_op1_reg[7:0] < 8'd1 || comp_op1_reg[7:0] > 8'd32)) ||
                                    ((comp_code == COMP_OP_LSHIFT || comp_code == COMP_OP_RSHIFT || comp_code == COMP_OP_ARSHIFT) && (comp_op1_reg[7:6] != 2'b00)));
 
    always @ (*) begin
        case(comp_op1)
            3'd0: comp_op1_reg = comp_r0;
            3'd1: comp_op1_reg = comp_r1;
            3'd2: comp_op1_reg = comp_r2;
            3'd3: comp_op1_reg = comp_r3;
            3'd4: comp_op1_reg = comp_r4;
            3'd5: comp_op1_reg = comp_r5;
            3'd6: comp_op1_reg = comp_r6;
            3'd7: comp_op1_reg = comp_r7;
        endcase
    end

    // Write with tlast status
    assign sts_write_w_tlast = (|write_cmd) && write_ack && status_tlast_out;

    // Instruction Distribution
    // Assumption:
    // If interrupt_en and corresponding interrupt happen, the whole instruction won't be executed
    assign instruction_valid = !((interrupt_en_status && status_interrupt) || (interrupt_en_illegal && (|err_illegal_cmd)));
    assign pc_running = !pc_suspend && !pc_hold_by_read && !pc_hold_by_write && !pc_hold_by_last_instr;

    assign read_cmd = (instruction_valid && (pc_running || pc_hold_by_read))? read : 4'd0;
    assign write_cmd = (instruction_valid && (pc_running || pc_hold_by_write))? write : 4'd0;
    assign comp_opcode = (instruction_valid && pc_running)? comp_code : COMP_OP_NOP;

    assign shuffle_bank_sel = 5'(shuffle -1'b1);
    assign comp_r0_shuffle_en = (instruction_valid && pc_running && (|shuffle))? shuffle_bank[shuffle_bank_sel][0] : 1'b0;
    assign comp_r1_shuffle_en = (instruction_valid && pc_running && (|shuffle))? shuffle_bank[shuffle_bank_sel][1] : 1'b0;
    assign comp_r2_shuffle_en = (instruction_valid && pc_running && (|shuffle))? shuffle_bank[shuffle_bank_sel][2] : 1'b0;
    assign comp_r3_shuffle_en = (instruction_valid && pc_running && (|shuffle))? shuffle_bank[shuffle_bank_sel][3] : 1'b0;
    assign out_buf_shuffle_en = (instruction_valid && pc_running && (|shuffle))? shuffle_bank[shuffle_bank_sel][4] : 1'b0;

    assign comp_r0_shuffle_slot = shuffle_bank[shuffle_bank_sel][6:5];
    assign comp_r1_shuffle_slot = shuffle_bank[shuffle_bank_sel][8:7];
    assign comp_r2_shuffle_slot = shuffle_bank[shuffle_bank_sel][10:9];
    assign comp_r3_shuffle_slot = shuffle_bank[shuffle_bank_sel][12:11];
    assign out_buf_shuffle_slot = shuffle_bank[shuffle_bank_sel][15:13];


    // Use additional pc register keep_pc to make sure jump evaluation and clear_status happens at the same cycle as all the other operation
    // Means, when pc hold by read or write happens, all read/write/compute/shuffle/jump evaluation happens at the first cycle of a SW cycle
    // The actual pc jump happens at the end of a SW cycle
    // Ideally all the operations should happen at the last cycle of a SW cycle, but that increases the critical path timing

    // PC Control
    // pc register
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            pc <= 7'd0;
        end
        else if (srst) begin
            pc <= 7'd0;
        end
        else begin
            // pc hold conditions
            // 1. pc_suspend; 2. interrupt_en and interrupt happen; 3. read_ack not received when read; 4. write_ack not received when write; 5. pc goes to last instruction and no wraparound
            if(!(pc_suspend || !instruction_valid || ((|read_cmd) && !read_ack) || ((|write_cmd) && !write_ack) || ((pc == instruction_tr_idx) && pc_nowrap)))
                pc <= next_pc;
        end
    end

    reg [6:0] keep_pc;
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            keep_pc <= 7'd0;
            stored_pc <= 7'd0;
        end
        else if (srst) begin
            keep_pc <= 7'd0;
            stored_pc <= 7'd0;
        end
        else begin
            keep_pc <= next_pc;
            stored_pc <= next_stored_pc;
        end
    end

    assign next_pc_by_jump = pc + jump_offset + 1'b1;
    assign next_pc_by_inc = (pc == instruction_tr_idx)? 7'b0 : (pc + 1'b1);
    assign next_pc_by_store = (stored_pc == instruction_tr_idx)? 7'b0 : (stored_pc + 1'b1);

    always @ (*) begin // use 2-section SM structure for pc mainly for the clear status signals
        next_pc = keep_pc;
        next_stored_pc = stored_pc;

        clear_status_result_zero = 1'b0;
        clear_status_result_neg = 1'b0;
        clear_status_general_0 = 1'b0;
        clear_status_general_1 = 1'b0;
        clear_status_general_2 = 1'b0;

        // pc jump
        if (instruction_valid && pc_running) begin
            case(jump_condition)
                3'd0: next_pc = next_pc_by_jump;
                3'd1: 
                    if (status_result_zero) begin
                        next_pc = next_pc_by_jump;
                        clear_status_result_zero = 1'b1;
                    end
                    else 
                        next_pc = next_pc_by_inc;
                3'd2: 
                    if (status_result_neg) begin
                        next_pc = next_pc_by_jump;
                        clear_status_result_neg = 1'b1;
                    end
                    else 
                        next_pc = next_pc_by_inc;
                3'd3: 
                    if (status_general_0) begin
                        next_pc = next_pc_by_jump;
                        clear_status_general_0 = 1'b1;
                    end
                    else 
                        next_pc = next_pc_by_inc;
                3'd4: 
                    if (status_general_1) begin
                        next_pc = next_pc_by_jump;
                        clear_status_general_1 = 1'b1;
                    end
                    else 
                        next_pc = next_pc_by_inc;
                3'd5: 
                    if (status_general_2) begin
                        next_pc = next_pc_by_jump;
                        clear_status_general_2 = 1'b1;
                    end
                    else 
                        next_pc = next_pc_by_inc;
                3'd6: 
                    begin
                        next_pc = next_pc_by_jump;
                        next_stored_pc = pc;
                    end
                3'd7: next_pc = next_pc_by_store;
            endcase
        end
    end
    
    // PC status register
    // pc_suspend
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            pc_suspend <= 1'b1;
        else if (srst)
            pc_suspend <= 1'b1;
        else 
            if (!instruction_valid)
                pc_suspend <= 1'b1;
            else if (pc_start) 
                pc_suspend <= 1'b0;
    end

    // pc_hold_by_read
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            pc_hold_by_read <= 1'b0;
        else if (srst)
            pc_hold_by_read <= 1'b0;
        else 
            if ((|read_cmd) && !read_ack)
                pc_hold_by_read <= 1'b1;
            else
                pc_hold_by_read <= 1'b0;
    end

    // pc_hold_by_write
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            pc_hold_by_write <= 1'b0;
        else if (srst)
            pc_hold_by_write <= 1'b0;
        else 
            if ((|write_cmd) && !write_ack)
                pc_hold_by_write <= 1'b1;
            else
                pc_hold_by_write <= 1'b0;
    end

    // pc_hold_by_last_instr
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            pc_hold_by_last_instr <= 1'b0;
        else if (srst)
            pc_hold_by_last_instr <= 1'b0;
        else 
            if ((pc == instruction_tr_idx) && pc_nowrap)
                pc_hold_by_last_instr <= 1'b1;
    end

endmodule
