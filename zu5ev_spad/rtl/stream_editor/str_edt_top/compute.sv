// Computation and compute register updates

// Register update priority:
// CPU config > compute > shuffle

// Shuffle Mux Sel for compute registers occupied 8 bits
// mux_sel[7:6] == 2'b00: maintain its own value
// mux_sel[7:6] == 2'b01: select from read_buf with mux_sel[5:0]
// mux_sel[7:6] == 2'b10: 1'b0; mux_sel[7:6] == 2'b11: 1'b1


module compute
(
    input clk,
    input rst_n,
    input srst,

    // shuffle control
    input       comp_r0_shuffle_en,
    input       comp_r1_shuffle_en,
    input       comp_r2_shuffle_en,
    input       comp_r3_shuffle_en,
    input [1:0] comp_r0_shuffle_slot,
    input [1:0] comp_r1_shuffle_slot,
    input [1:0] comp_r2_shuffle_slot,
    input [1:0] comp_r3_shuffle_slot,
/*
    input [7:0] comp_r0_shuffle_sel [0:4*64-1], // TODO: use 1d array instead of 2d if DC doesn't support
    input [7:0] comp_r1_shuffle_sel [0:4*64-1],
    input [7:0] comp_r2_shuffle_sel [0:4*64-1],
    input [7:0] comp_r3_shuffle_sel [0:4*64-1],
*/
    input [7:0] comp_r0_shuffle_sel [0:3][0:63],
    input [7:0] comp_r1_shuffle_sel [0:3][0:63],
    input [7:0] comp_r2_shuffle_sel [0:3][0:63],
    input [7:0] comp_r3_shuffle_sel [0:3][0:63],

    // compute lut
    input [7:0] compute_lut [0:255],

    // shuffle data in
    input [63:0] read_buf,
    input [3:0]  read_counter,

    // compute control
    input [4:0]  opcode,
    input [3:0]  dst,
    input [2:0]  op0,
    input [2:0]  op1,
    input        op1_type,
    input [6:0]  immediate,

    // CPU direct configuration
    input        comp_cfg_wr,
    input [3:0]  comp_cfg_addr,
    input [31:0] comp_cfg_wdata,
    input        clear_interrupt,

    // compute configuration
    input        comp_saturate,

    // status register self-cleared by jump
    input        clear_status_result_zero,
    input        clear_status_result_neg,
    input        clear_status_general_0,
    input        clear_status_general_1,
    input        clear_status_general_2,

    // compute registers
    output reg [63:0] comp_r0,
    output reg [63:0] comp_r1,
    output reg [63:0] comp_r2,
    output reg [63:0] comp_r3,
    output reg [63:0] comp_r4,
    output reg [63:0] comp_r5,
    output reg [63:0] comp_r6,
    output reg [63:0] comp_r7,
    output reg [63:0] comp_rout,

    // status registers
    output reg        status_result_zero,
    output reg        status_result_neg,
    output reg        status_general_0,
    output reg        status_general_1,
    output reg        status_general_2,
    output reg        status_interrupt,
    output reg        status_tlast_out,
    output reg [1:0]  status_tdest_out

);

    // Compute operations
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

    // shuffle signals
    wire [63:0] comp_r0_shuffle_mid;
    wire [63:0] comp_r1_shuffle_mid;
    wire [63:0] comp_r2_shuffle_mid;
    wire [63:0] comp_r3_shuffle_mid;

    wire [63:0] comp_r0_shuffle_out;
    wire [63:0] comp_r1_shuffle_out;
    wire [63:0] comp_r2_shuffle_out;
    wire [63:0] comp_r3_shuffle_out;


    // compute signals
    reg  [63:0] compute_out;

    reg  [63:0] op_a;
    reg  [63:0] op_b;
    reg  [63:0] op_dst;

    wire [63:0] mov_out;

    wire        add64_sub;
    wire [63:0] add64_out;

    wire        vadd_sub;
    wire [31:0] vadd_out_0;
    wire [31:0] vadd_out_1;
    wire [63:0] add32_out;
    wire [63:0] vadd_out;

    wire [63:0] mul_out;

    wire [31:0] sclamp_out_0;
    wire [31:0] sclamp_out_1;
    wire [63:0] sclamp_out;
    wire [31:0] uclamp_out_0;
    wire [31:0] uclamp_out_1;
    wire [63:0] uclamp_out;

    wire        sign_ext_s;
    wire [31:0] ext_out_0;
    wire [31:0] ext_out_1;
    wire [63:0] ext_out;

    wire        shift_dir;
    wire        shift_arithmetic;
    wire [63:0] shift_out;

    wire        max_min_sel;
    wire [31:0] max_min_out_0;
    wire [31:0] max_min_out_1;
    wire [63:0] max_min_out;

    wire [63:0] lut_out;


    // 1. Register updates
    // Compute Register 0 - 3 (Support CPU config, shuffle and compute)
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r0 <= 64'd0;
        else if (srst)
            comp_r0 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b0000))
                comp_r0 <= {comp_r0[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b0001))
                comp_r0 <= {comp_cfg_wdata[31:0], comp_r0[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd0))
                comp_r0 <= compute_out;
            else if (comp_r0_shuffle_en)
                comp_r0 <= comp_r0_shuffle_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r1 <= 64'd0;
        else if (srst)
            comp_r1 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b0010))
                comp_r1 <= {comp_r1[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b0011))
                comp_r1 <= {comp_cfg_wdata[31:0], comp_r1[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd1))
                comp_r1 <= compute_out;
            else if (comp_r1_shuffle_en)
                comp_r1 <= comp_r1_shuffle_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r2 <= 64'd0;
        else if (srst)
            comp_r2 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b0100))
                comp_r2 <= {comp_r2[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b0101))
                comp_r2 <= {comp_cfg_wdata[31:0], comp_r2[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd2))
                comp_r2 <= compute_out;
            else if (comp_r2_shuffle_en)
                comp_r2 <= comp_r2_shuffle_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r3 <= 64'd0;
        else if (srst)
            comp_r3 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b0110))
                comp_r3 <= {comp_r3[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b0111))
                comp_r3 <= {comp_cfg_wdata[31:0], comp_r3[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd3))
                comp_r3 <= compute_out;
            else if (comp_r3_shuffle_en)
                comp_r3 <= comp_r3_shuffle_out;
    end

    // Compute Register 4 - 7 (Support CPU config and compute)
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r4 <= 64'd0;
        else if (srst)
            comp_r4 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b1000))
                comp_r4 <= {comp_r4[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b1001))
                comp_r4 <= {comp_cfg_wdata[31:0], comp_r4[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd4)) 
                comp_r4 <= compute_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r5 <= 64'd0;
        else if (srst)
            comp_r5 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b1010))
                comp_r5 <= {comp_r5[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b1011))
                comp_r5 <= {comp_cfg_wdata[31:0], comp_r5[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd5)) 
                comp_r5 <= compute_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r6 <= 64'd0;
        else if (srst)
            comp_r6 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b1100))
                comp_r6 <= {comp_r6[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b1101))
                comp_r6 <= {comp_cfg_wdata[31:0], comp_r6[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd6)) 
                comp_r6 <= compute_out;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_r7 <= 64'd0;
        else if (srst)
            comp_r7 <= 64'd0;
        else 
            if (comp_cfg_wr && (comp_cfg_addr == 4'b1110))
                comp_r7 <= {comp_r7[63:32], comp_cfg_wdata[31:0]};
            else if (comp_cfg_wr && (comp_cfg_addr == 4'b1111))
                comp_r7 <= {comp_cfg_wdata[31:0], comp_r7[31:0]};

            else if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd7)) 
                comp_r7 <= compute_out;
    end

    // Compute out register (Support compute)
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            comp_rout <= 64'd0;
        else if (srst)
            comp_rout <= 64'd0;
        else 
            if ((opcode > COMP_OP_NOP) && (opcode < COMP_OP_STATUS) && (dst == 4'd8)) 
                comp_rout <= compute_out;
    end

    // Set Status register
    // status_result_zero, status_result_neg -- set by set status op and some compute results, clear by jump
    // only update status registers when dst is valid
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            status_result_zero <= 1'b0;
        else if (srst)
            status_result_zero <= 1'b0;
        else
            if ((opcode == COMP_OP_STATUS) && (dst == 4'd0))
                status_result_zero <= immediate[0]; 

            else if ((dst <= 4'd8) && ((opcode == COMP_OP_ADD64) || (opcode == COMP_OP_SUB64) || (opcode == COMP_OP_MUL) 
                    || (opcode == COMP_OP_LSHIFT) || (opcode == COMP_OP_RSHIFT) || (opcode == COMP_OP_ARSHIFT)))
                status_result_zero <= (compute_out == 64'b0)? 1'b1 : 1'b0; 

            else if ((dst <= 4'd8) && ((opcode == COMP_OP_ADD32) || (opcode == COMP_OP_SUB32)))
                status_result_zero <= (compute_out[31:0] == 32'b0)? 1'b1 : 1'b0;

            else if (clear_status_result_zero)
                status_result_zero <= 1'b0;

    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            status_result_neg <= 1'b0;
        else if (srst)
            status_result_neg <= 1'b0;
        else 
            if ((opcode == COMP_OP_STATUS) && (dst == 4'd1))
                    status_result_neg <= immediate[0];

            else if ((dst <= 4'd8) && ((opcode == COMP_OP_ADD64) || (opcode == COMP_OP_SUB64) || (opcode == COMP_OP_MUL) || (opcode == COMP_OP_ARSHIFT)))
                status_result_neg <= compute_out[63];

            else if ((dst <= 4'd8) && ((opcode == COMP_OP_ADD32) || (opcode == COMP_OP_SUB32)))
                status_result_neg <= compute_out[31];

            else if (clear_status_result_neg)
                status_result_neg <= 1'b0;
    end

    // status_general -- set only by set status op, clear by jump
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) 
            status_general_0 <= 1'b0;
        else if (srst) 
            status_general_0 <= 1'b0;
        else 
            if ((opcode == COMP_OP_STATUS) && (dst == 4'd2))
                status_general_0 <= immediate[0];
            else if (clear_status_general_0)
                status_general_0 <= 1'b0;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) 
            status_general_1 <= 1'b0;
        else if (srst) 
            status_general_1 <= 1'b0;
        else 
            if ((opcode == COMP_OP_STATUS) && (dst == 4'd3))
                status_general_1 <= immediate[0];
            else if (clear_status_general_1)
                status_general_1 <= 1'b0;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) 
            status_general_2 <= 1'b0;
        else if (srst) 
            status_general_2 <= 1'b0;
        else 
            if ((opcode == COMP_OP_STATUS) && (dst == 4'd4))
                status_general_2 <= immediate[0];
            else if (clear_status_general_2)
                status_general_2 <= 1'b0;
    end

    // status_interrupt -- set by set status op, clear by clear_interrupt
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            status_interrupt <= 1'b0;
        else if (srst)
            status_interrupt <= 1'b0;
        else 
            if (clear_interrupt)
                status_interrupt <= 1'b0;
            else if ((opcode == COMP_OP_STATUS) && (dst == 4'd5))
                status_interrupt <= immediate[0];
    end

    // status_tlast_out, status_tdest_out -- set only by set status op
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            status_tlast_out <= 1'b0;
            status_tdest_out <= 2'b0;
        end
        else if (srst) begin
            status_tlast_out <= 1'b0;
            status_tdest_out <= 2'b0;
        end
        else begin
            if (opcode == COMP_OP_STATUS) begin
                if (dst == 4'd7)
                    status_tlast_out <= immediate[0];
                if (dst == 4'd8)
                    status_tdest_out <= immediate[1:0];
            end
        end
    end

    // 2. Shuffle for compute register 0 - 3
    genvar i;
/*
    generate
        for(i = 0; i < 64; i = i + 1) begin: gen_comp_r_mux
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_0(read_buf, comp_r0_shuffle_sel[(comp_r0_shuffle_slot<<6) + i][5:0], comp_r0_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_0 ({2'b10, comp_r0_shuffle_mid[i], comp_r0[i]}, comp_r0_shuffle_sel[(comp_r0_shuffle_slot<<6) + i][7:6], comp_r0_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_1(read_buf, comp_r1_shuffle_sel[(comp_r1_shuffle_slot<<6) + i][5:0], comp_r1_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_1 ({2'b10, comp_r1_shuffle_mid[i], comp_r1[i]}, comp_r1_shuffle_sel[(comp_r1_shuffle_slot<<6) + i][7:6], comp_r1_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_2(read_buf, comp_r2_shuffle_sel[(comp_r2_shuffle_slot<<6) + i][5:0], comp_r2_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_2 ({2'b10, comp_r2_shuffle_mid[i], comp_r2[i]}, comp_r2_shuffle_sel[(comp_r2_shuffle_slot<<6) + i][7:6], comp_r2_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_3(read_buf, comp_r3_shuffle_sel[(comp_r3_shuffle_slot<<6) + i][5:0], comp_r3_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_3 ({2'b10, comp_r3_shuffle_mid[i], comp_r3[i]}, comp_r3_shuffle_sel[(comp_r3_shuffle_slot<<6) + i][7:6], comp_r3_shuffle_out[i]);
         end
    endgenerate
*/
    generate
        for(i = 0; i < 64; i = i + 1) begin: gen_comp_r_mux
            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_0(read_buf, comp_r0_shuffle_sel[comp_r0_shuffle_slot][i][5:0], comp_r0_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_0 ({2'b10, comp_r0_shuffle_mid[i], comp_r0[i]}, comp_r0_shuffle_sel[comp_r0_shuffle_slot][i][7:6], comp_r0_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_1(read_buf, comp_r1_shuffle_sel[comp_r1_shuffle_slot][i][5:0], comp_r1_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_1 ({2'b10, comp_r1_shuffle_mid[i], comp_r1[i]}, comp_r1_shuffle_sel[comp_r1_shuffle_slot][i][7:6], comp_r1_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_2(read_buf, comp_r2_shuffle_sel[comp_r2_shuffle_slot][i][5:0], comp_r2_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_2 ({2'b10, comp_r2_shuffle_mid[i], comp_r2[i]}, comp_r2_shuffle_sel[comp_r2_shuffle_slot][i][7:6], comp_r2_shuffle_out[i]);

            mux_Nto1 #(.DIN_WIDTH(64), .SEL_WIDTH(6)) u_mux64_3(read_buf, comp_r3_shuffle_sel[comp_r3_shuffle_slot][i][5:0], comp_r3_shuffle_mid[i]);
            mux_Nto1 #(.DIN_WIDTH(4),  .SEL_WIDTH(2)) u_mux4_3 ({2'b10, comp_r3_shuffle_mid[i], comp_r3[i]}, comp_r3_shuffle_sel[comp_r3_shuffle_slot][i][7:6], comp_r3_shuffle_out[i]);
         end
    endgenerate

    // 3. Computation operations

    // compute_out selection
    always @ (*) begin
        case(opcode)
            COMP_OP_MOV    : compute_out = mov_out;
            COMP_OP_ADD32  : compute_out = add32_out;
            COMP_OP_SUB32  : compute_out = add32_out;
            COMP_OP_VADD32 : compute_out = vadd_out;
            COMP_OP_VSUB32 : compute_out = vadd_out;
            COMP_OP_ADD64  : compute_out = add64_out;
            COMP_OP_SUB64  : compute_out = add64_out;
            COMP_OP_MUL    : compute_out = mul_out;
            COMP_OP_SCLAMP : compute_out = sclamp_out;
            COMP_OP_UCLAMP : compute_out = uclamp_out;
            COMP_OP_SEXT   : compute_out = ext_out;
            COMP_OP_UEXT   : compute_out = ext_out;
            COMP_OP_LSHIFT : compute_out = shift_out;
            COMP_OP_RSHIFT : compute_out = shift_out;
            COMP_OP_ARSHIFT: compute_out = shift_out;
            COMP_OP_MAX    : compute_out = max_min_out;
            COMP_OP_MIN    : compute_out = max_min_out;
            COMP_OP_LUT    : compute_out = lut_out;
            default   : compute_out = 64'b0;
        endcase
    end

    // op_a selection by op0
    always @ (*) begin
        case(op0)
            3'd0: op_a = comp_r0;
            3'd1: op_a = comp_r1;
            3'd2: op_a = comp_r2;
            3'd3: op_a = comp_r3;
            3'd4: op_a = comp_r4;
            3'd5: op_a = comp_r5;
            3'd6: op_a = comp_r6;
            3'd7: op_a = comp_r7;
        endcase
    end

    // op_b selection by op1
    always @ (*) begin
        if (op1_type == COMP_OP1_TYPE_IMM)
            // different opcode has different usage of imm
            if (opcode == COMP_OP_VADD32 || opcode == COMP_OP_VSUB32 || opcode == COMP_OP_MAX || opcode == COMP_OP_MIN)
                op_b = {{25{immediate[6]}}, immediate, {25{immediate[6]}}, immediate};

            else if (opcode == COMP_OP_SCLAMP)
                if ((immediate > 0) && (immediate <=32))
                    op_b = 64'({32{1'b1}} << 5'(immediate-7'd1));
                else
                    op_b = {1'b0, {32{1'b1}}, {31{1'b0}}};
            else if (opcode == COMP_OP_UCLAMP)
                if ((immediate > 0) && (immediate <=32))
                    op_b = {32'({32{1'b1}} >> 5'(7'd32 - immediate)), 32'd0}; 
                else
                    op_b = {{32{1'b1}}, 32'd0};

            else if (opcode == COMP_OP_LUT)
                op_b = {57'b0, immediate};
            else
                op_b = {{57{immediate[6]}}, immediate};
        else
            case(op1)
                3'd0: op_b = comp_r0;
                3'd1: op_b = comp_r1;
                3'd2: op_b = comp_r2;
                3'd3: op_b = comp_r3;
                3'd4: op_b = comp_r4;
                3'd5: op_b = comp_r5;
                3'd6: op_b = comp_r6;
                3'd7: op_b = comp_r7;
            endcase
    end

    // op_dst selection by dst - use for partially retain registers value
    always @ (*) begin
        case(dst)
            4'd0: op_dst = comp_r0;
            4'd1: op_dst = comp_r1;
            4'd2: op_dst = comp_r2;
            4'd3: op_dst = comp_r3;
            4'd4: op_dst = comp_r4;
            4'd5: op_dst = comp_r5;
            4'd6: op_dst = comp_r6;
            4'd7: op_dst = comp_r7;
            4'd8: op_dst = comp_rout;
            default: op_dst = 64'd0;
        endcase
    end

    // Operations

    // MOV
    // op0 = 0, Copy 64 bit value of op1 or imm to dst.
    // op0 = 1, copy read counter reg to dst.
    assign mov_out = (opcode == COMP_OP_MOV)? 
                     (op0 == 3'd0)? op_b : 
                     (op0 == 3'd1)? {60'd0, read_counter} : 64'd0 : 64'd0;

    // ADD64/SUB64 - 64-bit Adder
    assign add64_sub = (opcode == COMP_OP_SUB64)? 1'b1: 1'b0;
    adder #(
        .IN_WIDTH(64),
        .OUT_WIDTH(64)
    ) u_add (
        .saturate(comp_saturate),
        .sub(add64_sub),
        .a(op_a),
        .b(op_b),
        .dout(add64_out)
    );

    // ADD32/SUB32/VADD32/VSUB32 - 32-bit Adder
    assign vadd_sub = (opcode == COMP_OP_SUB32 || opcode == COMP_OP_VSUB32)? 1'b1: 1'b0;
    adder #(
        .IN_WIDTH(32),
        .OUT_WIDTH(32)
    ) u_vadd_0 (
        .saturate(comp_saturate),
        .sub(vadd_sub),
        .a(op_a[31:0]),
        .b(op_b[31:0]),
        .dout(vadd_out_0)
    );
    adder #(
        .IN_WIDTH(32),
        .OUT_WIDTH(32)
    ) u_vadd_1 (
        .saturate(comp_saturate),
        .sub(vadd_sub),
        .a(op_a[63:32]),
        .b(op_b[63:32]),
        .dout(vadd_out_1)
    );
    assign add32_out = {op_dst[63:32], vadd_out_0}; 
    assign vadd_out = {vadd_out_1, vadd_out_0};

    // MUL (32x16)
    multiplier #(
        .A_WIDTH(32),
        .B_WIDTH(16),
        .OUT_WIDTH(64)
    ) u_mul (
        .a(op_a[31:0]),
        .b(op_b[15:0]),
        .dout(mul_out)
    );

    // SCLAMP
    sclamp #(.DATA_WIDTH(32)) u_sclamp_0 (
        .din(op_a[31:0]),
        .min(op_b[31:0]),
        .max(op_b[63:32]),
        .dout(sclamp_out_0)
    );
    sclamp #(.DATA_WIDTH(32)) u_sclamp_1 (
        .din(op_a[63:32]),
        .min(op_b[31:0]),
        .max(op_b[63:32]),
        .dout(sclamp_out_1)
    );
    assign sclamp_out = {sclamp_out_1, sclamp_out_0};

    // UCLAMP
    uclamp #(.DATA_WIDTH(32)) u_uclamp_0 (
        .din(op_a[31:0]),
        .min(op_b[31:0]),
        .max(op_b[63:32]),
        .dout(uclamp_out_0)
    );
    uclamp #(.DATA_WIDTH(32)) u_uclamp_1 (
        .din(op_a[63:32]),
        .min(op_b[31:0]),
        .max(op_b[63:32]),
        .dout(uclamp_out_1)
    );
    assign uclamp_out = {uclamp_out_1, uclamp_out_0};

    // SEXTEND/UEXTEND
    assign sign_ext_s = (opcode == COMP_OP_SEXT)? 1'b1: 1'b0;
    sign_ext #(
        .DATA_WIDTH(32),
        .OP_WIDTH(8)
    ) u_sign_ext_0 (
        .sign(sign_ext_s),
        .valid_width(op_b[7:0]),
        .din(op_a[31:0]),
        .dout(ext_out_0)
    );
    sign_ext #(
        .DATA_WIDTH(32),
        .OP_WIDTH(8) 
    ) u_sign_ext_1 (
        .sign(sign_ext_s),
        .valid_width(op_b[7:0]),
        .din(op_a[63:32]),
        .dout(ext_out_1)
    );
    assign ext_out = {ext_out_1, ext_out_0};

    // LSHIFT/RSHIFT/ARSHIFT
    assign shift_dir = (opcode == COMP_OP_LSHIFT)? 1'b1: 1'b0;
    assign shift_arithmetic = (opcode == COMP_OP_ARSHIFT)? 1'b1: 1'b0;
    shifter #(
        .DATA_WIDTH(64),
        .SHIFT_WIDTH(6)
    ) u_shifter (
        .direction(shift_dir),
        .arithmetic(shift_arithmetic),
        .value(op_b[5:0]),
        .din(op_a),
        .dout(shift_out)
    );

    // MAX/MIN
    assign max_min_sel = (opcode == COMP_OP_MAX)? 1'b1: 1'b0;
    max_min #(
        .DATA_WIDTH(32)
    ) u_max_min_0 (
        .sel(max_min_sel),
        .a(op_a[31:0]),
        .b(op_b[31:0]),
        .dout(max_min_out_0)
    );
    max_min #(
        .DATA_WIDTH(32)
    ) u_max_min_1 (
        .sel(max_min_sel),
        .a(op_a[63:32]),
        .b(op_b[63:32]),
        .dout(max_min_out_1)
    );
    assign max_min_out = {max_min_out_1, max_min_out_0};

    // LUT
    assign lut_out = {op_dst[63:8], compute_lut[op_b[7:0]]};



endmodule
