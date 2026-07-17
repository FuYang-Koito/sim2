// AHB to CFG interface
// The following functionalities not supported
// 1. HSIZE (byte_en) - assume hsize always 3'b010 (32b)

module ahb2cfg #(
    parameter AHB_DWIDTH = 32,
    parameter AHB_AWIDTH = 12,
    parameter CFG_DWIDTH = 32,
    parameter CFG_AWIDTH = 10
)
(
    input  clk,
    input  rstn,

    // AHB interface
    input  ahb_hsel,
    input  ahb_hwrite,
    input  [1:0] ahb_htrans,
    input  [AHB_AWIDTH-1:0] ahb_haddr,
    input  [AHB_DWIDTH-1:0] ahb_hwdata,
    input  ahb_hready,
    output ahb_hreadyout,
//    output ahb_hresp,
//    output [AHB_DWIDTH-1:0] ahb_hrdata,

    // CFG interface
    output reg cfg_wr,
    output reg cfg_rd,
    output reg [CFG_AWIDTH-1:0] cfg_addr,
    output reg [CFG_DWIDTH-1:0] cfg_wrdata,
//    input  [CFG_DWIDTH-1:0] cfg_rddata,
    input  cfg_rdvalid
//    input  cfg_error
);
    // htrans parameters
    localparam TRANS_IDLE = 2'b00;
    localparam TRANS_BUSY = 2'b01;
    localparam TRANS_NONSEQ = 2'b10;
    localparam TRANS_SEQ = 2'b11;

    // FSM parameters
    localparam IDLE = 2'b00;
    localparam WRITE = 2'b01;
    localparam READ = 2'b10;
    // WRITE operates as Moore FSM while READ as Mealy FSM, a Read-after-Write stage to handle Write-to-Read transition 
    localparam RAW = 2'b11; 
//    localparam ERROR = 2'b11;

    // Control signals
    reg [1:0] curr_state, next_state;

    // AHB registers and signals
    wire valid_trans;
    reg [AHB_AWIDTH-1:0] ahb_haddr_r;
    reg ready;
    reg resp;

    // Valid transaction indicator
//    assign valid_trans = ahb_hsel && ahb_hready && ready && ((ahb_htrans == TRANS_NONSEQ) || (ahb_htrans == TRANS_SEQ));
    assign valid_trans = ahb_hsel && ahb_hready && ((ahb_htrans == TRANS_NONSEQ) || (ahb_htrans == TRANS_SEQ));

    // AHB control signal register
    always @(posedge clk, negedge rstn) begin
        if (~rstn) begin
            ahb_haddr_r <= 0;
        end
        else begin
            if (valid_trans && ready) begin
                ahb_haddr_r <= ahb_haddr;
            end
        end
    end

    // AHB state machine
    always @(posedge clk, negedge rstn) begin
        if (~rstn) begin
            curr_state <= IDLE;
        end
        else begin
            curr_state <= next_state;
        end
    end

    always @(*) begin
        next_state = curr_state;
        case(curr_state)
            IDLE: 
                begin
                    if (valid_trans) begin
                        if (ahb_hwrite)
                            next_state = WRITE;
                        else
                            next_state = READ;
                    end
                end
            WRITE:
                begin
//                    if (cfg_error) begin
//                        next_state = ERROR;
//                    end
                    if (valid_trans) begin
                        if (ahb_hwrite)
                            next_state = WRITE;
                        else
                            next_state = RAW;
                    end
                    else begin
                        next_state = IDLE;
                    end
                end
            READ:
                begin
                    if (!cfg_rdvalid) begin
                        next_state = READ;
                    end
                    else if (valid_trans) begin
                        if (ahb_hwrite)
                            next_state = WRITE;
                        else
                            next_state = READ;
                    end
                    else begin
                        next_state = IDLE;
                    end
                end
            RAW:
                begin
                    next_state = READ;
                end

//            ERROR:
//                begin
//                    next_state = IDLE;
//                end
        endcase
    end

    // cfg rd/wr based on AHB states
    // Write -> Moore FSM
    // Read -> Mealy FSM
    always @(*) begin
        case(curr_state)
            IDLE: 
                begin
                    cfg_wr = 1'b0;
                    cfg_wrdata = 0;
                    if (valid_trans && !ahb_hwrite) begin // read
                        cfg_rd = 1'b1;
                        cfg_addr = ahb_haddr[AHB_AWIDTH-1:2];
                    end
                    else begin
                        cfg_rd = 1'b0;
                        cfg_addr = 0;
                    end
                end
            WRITE:
                begin
                    cfg_wr = 1'b1;
                    cfg_rd = 1'b0;
                    cfg_addr = ahb_haddr_r[AHB_AWIDTH-1:2];
                    cfg_wrdata = ahb_hwdata;
                end
            READ:
                begin
                    cfg_wr = 1'b0;
                    cfg_wrdata = 0;
                    if (cfg_rdvalid) begin
                        if (valid_trans && !ahb_hwrite) begin // read
                            cfg_rd = 1'b1;
                            cfg_addr = ahb_haddr[AHB_AWIDTH-1:2];
                        end
                        else begin
                            cfg_rd = 1'b0;
                            cfg_addr = 0;
                        end
                    end
                    else begin
                        cfg_rd = 1'b1;
                        cfg_addr = ahb_haddr_r[AHB_AWIDTH-1:2];
                    end
                end
            RAW:
                begin
                    cfg_wr = 1'b0;
                    cfg_rd = 1'b1;
                    cfg_addr = ahb_haddr_r[AHB_AWIDTH-1:2];
                    cfg_wrdata = 0;
                end
//            ERROR:
//                begin
//                    cfg_wr = 1'b0;
//                    cfg_rd = 1'b0;
//                    cfg_addr = 0;
//                    cfg_wrdata = 0;
//                end
        endcase
    end

    // AHB responses from cfg_rdvalid and cfg_error
    always @(*) begin
        case(curr_state)
            IDLE: 
                begin
                    resp = 1'b0;
                    ready = 1'b1;
                end
            WRITE:
                begin
//                    if (cfg_error) begin
//                        resp = 1'b1;
//                        ready = 1'b0;
//                    end
//                    else begin
                        resp = 1'b0;
                        ready = 1'b1;
//                    end
                end
            READ:
                begin
                    resp = 1'b0;
                    ready = cfg_rdvalid;
                end
            RAW:
                begin
                    resp = 1'b0;
                    ready = 1'b0;
                end
//            ERROR:
//                begin
//                    resp = 1'b1;
//                    ready = 1'b1;
//                end
        endcase
    end

    assign ahb_hreadyout = ready;
//    assign ahb_hresp = resp;
//    assign ahb_hrdata = cfg_rddata; // to eliminate feedthrough warning (LINT-29)

endmodule
