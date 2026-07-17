// CONTROL          0x000
// CONFIG           0x001 - 0x002
// STATUS           0x004 - 0x006
// COMP_R0 - 7      0x010 - 0x01F
// SHUFFLE_BANK     0x020 - 0x02F
// READ_BUF         0x030 - 0x031
// WRITE_BUF        0x032 - 0x033
// COMP_OUT         0x034 - 0x035
// COMPUTE_LUT      0x040 - 0x07F
// INSTRUCTION      0x100 - 0x1FF
// SHUFFLE_SEL_COMP 0x200 - 0x2FF
// SHUFFLE_SEL_OUT  0x300 - 0x3FF


module cfg_reg #(
    parameter CFG_AWIDTH = 10,
    parameter CFG_DWIDTH = 32
)
(
    input clk,
    input rst_n,

    input  [CFG_AWIDTH-1:0] cfg_addr,
    input                   cfg_wr,
    input                   cfg_rd,
    input  [CFG_DWIDTH-1:0] cfg_wrdata,
    output reg [CFG_DWIDTH-1:0] cfg_rddata,

    // cfg_wr distribution to Compute
    output reg       comp_cfg_wr,
    output reg [3:0] comp_cfg_addr,

    // Config signals
    output        cpu_srst,
    output        pc_start,
    output        clear_interrupt, 

    output [6:0]  instruction_tr_idx,
    output        interrupt_en_illegal,
    output        interrupt_en_status,
    output        interrupt_en_tlast,
    output        pc_nowrap,
    output        comp_saturate,

    output [4:0]  swb_tdest0,
    output [4:0]  swb_tdest1,
    output [4:0]  swb_tdest2,
    output [4:0]  swb_tdest3,

    // Config registers
    output reg [43:0] instruction [0:127],
    output reg [15:0] shuffle_bank [0:31],
/*
    output reg [7:0]  comp_r0_shuffle_sel [0:4*64-1],
    output reg [7:0]  comp_r1_shuffle_sel [0:4*64-1],
    output reg [7:0]  comp_r2_shuffle_sel [0:4*64-1],
    output reg [7:0]  comp_r3_shuffle_sel [0:4*64-1],
    output reg [9:0]  out_buf_shuffle_sel [0:8*64-1],
*/
    output reg [7:0]  comp_r0_shuffle_sel [0:3][0:63],
    output reg [7:0]  comp_r1_shuffle_sel [0:3][0:63],
    output reg [7:0]  comp_r2_shuffle_sel [0:3][0:63],
    output reg [7:0]  comp_r3_shuffle_sel [0:3][0:63],
    output reg [9:0]  out_buf_shuffle_sel [0:7][0:63],

    // compute lut
    output reg [7:0]  compute_lut [0:255],

    // status signals
    input         sts_write_w_tlast,
    input  [10:0] err_illegal_cmd,

    // Status registers
    input  [6:0]  current_pc,
    input  [6:0]  stored_pc,
    input         pc_suspend,
    input         pc_hold_by_read,
    input         pc_hold_by_write,

    input         status_result_zero,
    input         status_result_neg,
    input  [2:0]  status_general,
    input         status_interrupt,
    input         status_tlast_in,
    input         status_tlast_out,
    input  [1:0]  status_tdest_out,

    // Data registers
    input  [63:0] read_buf,
    input  [63:0] write_buf,
    input  [63:0] comp_r0,
    input  [63:0] comp_r1,
    input  [63:0] comp_r2,
    input  [63:0] comp_r3,
    input  [63:0] comp_r4,
    input  [63:0] comp_r5,
    input  [63:0] comp_r6,
    input  [63:0] comp_r7,
    input  [63:0] comp_rout,

    // interrupt
    output reg    interrupt

);
    // config registers
    reg [31:0] control;
    reg [31:0] config_general;
    reg [31:0] config_tdest;

    // status registers
    wire [31:0] status_pc;
    wire [31:0] status_reg;
    wire [31:0] status_int;

    reg         sts_write_w_tlast_r;
    reg  [10:0] err_illegal_cmd_r;

    // register write
    // CONTROL
    assign cpu_srst = control[0];
    assign pc_start = control[1];
    assign clear_interrupt = control[2];
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            control <= 32'd0;
        else 
            if (cfg_wr && cfg_addr == 10'h000) 
                control <= {29'b0, cfg_wrdata[2:0]};
    end

    // CONFIG_GENERAL
    assign instruction_tr_idx = config_general[6:0];
    assign interrupt_en_illegal = config_general[8];
    assign interrupt_en_status = config_general[9];
    assign interrupt_en_tlast = config_general[10];
    assign pc_nowrap = config_general[11];
    assign comp_saturate = config_general[12];
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            config_general <= 32'd0;
        else 
            if (cfg_wr && cfg_addr == 10'h001) 
                config_general <= {19'b0, cfg_wrdata[12:8], 1'b0, cfg_wrdata[6:0]};
    end

    // CONFIG_TDEST
    assign swb_tdest0 = config_tdest[4:0];
    assign swb_tdest1 = config_tdest[9:5];
    assign swb_tdest2 = config_tdest[14:10];
    assign swb_tdest3 = config_tdest[19:15];
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            config_tdest <= 32'd0;
        else 
            if (cfg_wr && cfg_addr == 10'h002) 
                config_tdest <= {12'b0, cfg_wrdata[19:0]};
    end

    // COMP_R0 - 7
    always @ (*) begin
        if (cfg_wr && cfg_addr[9:4] == 6'h01) begin
            comp_cfg_wr = 1'b1;
            comp_cfg_addr = cfg_addr[3:0];
        end
        else begin
            comp_cfg_wr = 1'b0;
            comp_cfg_addr = 4'd0;
        end
    end

    // INSTRUCTION
    //genvar i; // TODO: int i?
    int i;
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 128; i = i+1) begin:rst_instr
                instruction[i] <= 44'd0;
            end
        else 
            if (cfg_wr && (cfg_addr[9:8] == 2'b01)) begin
                    if (cfg_addr[0] == 1'b0)
                        instruction[cfg_addr[7:1]] <= {instruction[cfg_addr[7:1]][43:32], cfg_wrdata[31:0]};
                        // instruction[cfg_addr[7:1]][31:0] <= cfg_wrdata; // will this syntax work?
                    else
                        instruction[cfg_addr[7:1]] <= {cfg_wrdata[11:0], instruction[cfg_addr[7:1]][31:0]};
            end
    end

    // SHUFFLE_BANK
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 32; i = i+1) begin:rst_shfl_bank
                shuffle_bank[i] <= 16'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:4] == 6'h02)) begin           
                shuffle_bank[{cfg_addr[3:0], 1'b0}] <= cfg_wrdata[15:0];
                shuffle_bank[{cfg_addr[3:0], 1'b1}] <= cfg_wrdata[31:16];
            end
    end

    // COMPUTE_LUT
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 256; i = i+1) begin:rst_comp_lut
                compute_lut[i] <= 8'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'h1)) begin           
                compute_lut[{cfg_addr[5:0], 2'b00}] <= cfg_wrdata[7:0];
                compute_lut[{cfg_addr[5:0], 2'b01}] <= cfg_wrdata[15:8];
                compute_lut[{cfg_addr[5:0], 2'b10}] <= cfg_wrdata[23:16];
                compute_lut[{cfg_addr[5:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

/*
    // COMP_R0_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4*64; i = i+1) begin:rst_comp_r0_mux
                comp_r0_shuffle_sel[i] <= 8'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1000)) begin
                comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R1_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4*64; i = i+1) begin:rst_comp_r1_mux
                comp_r1_shuffle_sel[i] <= 8'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1001)) begin
                comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R2_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4*64; i = i+1) begin:rst_comp_r2_mux
                comp_r2_shuffle_sel[i] <= 8'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1010)) begin
                comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R3_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4*64; i = i+1) begin:rst_comp_r3_mux
                comp_r3_shuffle_sel[i] <= 8'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1011)) begin
                comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // OUT_BUF_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 8*64; i = i+1) begin:rst_out_mux
                out_buf_shuffle_sel[i] <= 10'd0;
            end
        else
            if (cfg_wr && (cfg_addr[9:8] == 2'b11)) begin
                out_buf_shuffle_sel[{cfg_addr[7:0], 1'b0}] <= cfg_wrdata[9:0];
                out_buf_shuffle_sel[{cfg_addr[7:0], 1'b1}] <= cfg_wrdata[25:16];
            end
    end
*/

    // COMP_R0_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4; i++) begin:rst_comp_r0_slot
                for (int j = 0; j < 64; j = j+1) begin:rst_mux
                    comp_r0_shuffle_sel[i][j] <= 8'd0;
                end
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1000)) begin
                comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R1_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4; i++) begin:rst_comp_r1_slot
                for (int j = 0; j < 64; j = j+1) begin:rst_mux
                    comp_r1_shuffle_sel[i][j] <= 8'd0;
                end
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1001)) begin
                comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R2_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4; i++) begin:rst_comp_r2_slot
                for (int j = 0; j < 64; j = j+1) begin:rst_mux
                    comp_r2_shuffle_sel[i][j] <= 8'd0;
                end
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1010)) begin
                comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // COMP_R3_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 4; i++) begin:rst_comp_r3_slot
                for (int j = 0; j < 64; j = j+1) begin:rst_mux
                    comp_r3_shuffle_sel[i][j] <= 8'd0;
                end
            end
        else
            if (cfg_wr && (cfg_addr[9:6] == 4'b1011)) begin
                comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}] <= cfg_wrdata[7:0];
                comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}] <= cfg_wrdata[15:8];
                comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}] <= cfg_wrdata[23:16];
                comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}] <= cfg_wrdata[31:24];
            end
    end

    // OUT_BUF_SHUFFLE_SEL
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            for (i = 0; i < 8; i++) begin:rst_out_buf_slot
                for (int j = 0; j < 64; j = j+1) begin:rst_mux
                    out_buf_shuffle_sel[i][j] <= 10'd0;
                end
            end
        else
            if (cfg_wr && (cfg_addr[9:8] == 2'b11)) begin
                out_buf_shuffle_sel[cfg_addr[7:5]][{cfg_addr[4:0], 1'b0}] <= cfg_wrdata[9:0];
                out_buf_shuffle_sel[cfg_addr[7:5]][{cfg_addr[4:0], 1'b1}] <= cfg_wrdata[25:16];
            end
    end

    // Read Registers
    assign status_pc = {9'b0, stored_pc, 1'b0, current_pc, 5'b0, pc_hold_by_write, pc_hold_by_read, pc_suspend};
    assign status_reg = {22'b0, status_tdest_out, status_tlast_out, status_tlast_in, status_interrupt, status_general, status_result_neg, status_result_zero};
    assign status_int = {20'b0, sts_write_w_tlast_r, err_illegal_cmd_r};

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            cfg_rddata <= 32'd0;
        end
        else begin
            if (cfg_rd)
                case(cfg_addr[9:8])
                    2'b00:
                        begin
                            // config and status
                            if (cfg_addr[9:3] == 7'b0)
                                case(cfg_addr[2:0])
                                    3'd0: cfg_rddata <= control;        // control
                                    3'd1: cfg_rddata <= config_general; // config_general
                                    3'd2: cfg_rddata <= config_tdest;   // config_tdest
                                    3'd4: cfg_rddata <= status_pc;      // status_pc
                                    3'd5: cfg_rddata <= status_reg;     // status_reg
                                    3'd6: cfg_rddata <= status_int;     // status_int
                                    default: cfg_rddata <= 32'd0;
                                endcase
                            // comp_r0 - r7
                            else if (cfg_addr[9:4] == 6'h01) 
                                case(cfg_addr[3:0])
                                    4'b0000: cfg_rddata <= comp_r0[31:0];
                                    4'b0001: cfg_rddata <= comp_r0[63:32];
                                    4'b0010: cfg_rddata <= comp_r1[31:0];
                                    4'b0011: cfg_rddata <= comp_r1[63:32];
                                    4'b0100: cfg_rddata <= comp_r2[31:0];
                                    4'b0101: cfg_rddata <= comp_r2[63:32];
                                    4'b0110: cfg_rddata <= comp_r3[31:0];
                                    4'b0111: cfg_rddata <= comp_r3[63:32];
                                    4'b1000: cfg_rddata <= comp_r4[31:0];
                                    4'b1001: cfg_rddata <= comp_r4[63:32];
                                    4'b1010: cfg_rddata <= comp_r5[31:0];
                                    4'b1011: cfg_rddata <= comp_r5[63:32];
                                    4'b1100: cfg_rddata <= comp_r6[31:0];
                                    4'b1101: cfg_rddata <= comp_r6[63:32];
                                    4'b1110: cfg_rddata <= comp_r7[31:0];
                                    4'b1111: cfg_rddata <= comp_r7[63:32];
                                endcase
                            // shuffle_bank
                            else if (cfg_addr[9:4] == 6'h02)
                                cfg_rddata <= {shuffle_bank[{cfg_addr[3:0], 1'b1}], shuffle_bank[{cfg_addr[3:0], 1'b0}]};

                            // RO data buffers
                            else if (cfg_addr[9:4] == 6'h03)
                                case(cfg_addr[3:0])
                                    4'd0: cfg_rddata <= read_buf[31:0];     // read_buf[31:0]
                                    4'd1: cfg_rddata <= read_buf[63:32];    // read_buf[63:32]
                                    4'd2: cfg_rddata <= write_buf[31:0];    // write_buf[31:0]
                                    4'd3: cfg_rddata <= write_buf[63:32];   // write_buf[63:32]
                                    4'd4: cfg_rddata <= comp_rout[31:0];    // comp_rout[31:0]
                                    4'd5: cfg_rddata <= comp_rout[63:32];   // comp_rout[63:32]
                                    default: cfg_rddata <= 32'd0;
                                endcase

                            // compute_lut
                            else if (cfg_addr[9:6] == 4'h1)
                                cfg_rddata <= {compute_lut[{cfg_addr[5:0], 2'b11}], compute_lut[{cfg_addr[5:0], 2'b10}], compute_lut[{cfg_addr[5:0], 2'b01}], compute_lut[{cfg_addr[5:0], 2'b00}]};
                            else
                                cfg_rddata <= 32'd0;
                        end
                    2'b01: // instruction
                        begin
                            if (cfg_addr[0] == 1'b0)
                                cfg_rddata <= instruction[cfg_addr[7:1]][31:0];
                            else
                                cfg_rddata <= {20'b0, instruction[cfg_addr[7:1]][43:32]};
                        end
/*
                    2'b10: // comp_r_shuffle_sel
                        begin
                            case(cfg_addr[7:6])
                                2'b00: cfg_rddata <= {comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b11}], comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b10}], comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b01}], comp_r0_shuffle_sel[{cfg_addr[5:0], 2'b00}]};
                                2'b01: cfg_rddata <= {comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b11}], comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b10}], comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b01}], comp_r1_shuffle_sel[{cfg_addr[5:0], 2'b00}]};
                                2'b10: cfg_rddata <= {comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b11}], comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b10}], comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b01}], comp_r2_shuffle_sel[{cfg_addr[5:0], 2'b00}]};
                                2'b11: cfg_rddata <= {comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b11}], comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b10}], comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b01}], comp_r3_shuffle_sel[{cfg_addr[5:0], 2'b00}]};
                            endcase
                        end
                    2'b11: // out_buf_shuffle_sel
                        begin
                            cfg_rddata <= {6'b0, out_buf_shuffle_sel[{cfg_addr[7:0], 1'b1}], 6'b0, out_buf_shuffle_sel[{cfg_addr[7:0], 1'b0}]};
                        end
*/
                    2'b10: // comp_r_shuffle_sel
                        begin
                            case(cfg_addr[7:6])
                                2'b00: cfg_rddata <= {comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}], comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}], comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}], comp_r0_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}]};
                                2'b01: cfg_rddata <= {comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}], comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}], comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}], comp_r1_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}]};
                                2'b10: cfg_rddata <= {comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}], comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}], comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}], comp_r2_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}]};
                                2'b11: cfg_rddata <= {comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b11}], comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b10}], comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b01}], comp_r3_shuffle_sel[cfg_addr[5:4]][{cfg_addr[3:0], 2'b00}]};
                            endcase
                        end
                    2'b11: // out_buf_shuffle_sel
                        begin
                            cfg_rddata <= {6'b0, out_buf_shuffle_sel[cfg_addr[7:5]][{cfg_addr[4:0], 1'b1}], 6'b0, out_buf_shuffle_sel[cfg_addr[7:5]][{cfg_addr[4:0], 1'b0}]};
                        end
                endcase
        end
    end

    // register error status and write_w_tlast and clear by clear_interrupt 
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            err_illegal_cmd_r <= 11'b0;
        else 
            if (clear_interrupt) 
                err_illegal_cmd_r <= 11'b0;
            else if (interrupt_en_illegal)
                err_illegal_cmd_r <= err_illegal_cmd_r | err_illegal_cmd;
    end

    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n)
            sts_write_w_tlast_r <= 1'b0;
        else 
            if (clear_interrupt) 
                sts_write_w_tlast_r <= 1'b0;
            else if (interrupt_en_tlast)
                sts_write_w_tlast_r <= sts_write_w_tlast_r | sts_write_w_tlast;
    end

    // interrupt
    always @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            interrupt <= 1'b0;
        end
        else begin
            if (clear_interrupt) 
                interrupt <= 1'b0;
            else if ((interrupt_en_status && status_interrupt) || (interrupt_en_illegal && (|err_illegal_cmd)) || (interrupt_en_tlast && sts_write_w_tlast))
                interrupt <= 1'b1;
        end
    end

endmodule
