module reg_to_axi
#(parameter AWIDTH = 10)
(
    input wire clk,
    input wire rst_n,
    
    input wire [AWIDTH-1:0] reg_addr,
    input wire [31:0] reg_w_data,
    output reg [31:0] reg_r_data,
    
    input wire reg_wr_req,
    input wire reg_rd_req,
    
    output reg [AWIDTH-1:0] axi_awaddr,
    input wire axi_awready,
    output reg axi_awvalid,
    input wire axi_wready,
    output reg axi_wvalid,
    output reg [31:0] axi_wdata,
    output reg [3:0] axi_wstrb,
    
    output reg [AWIDTH-1:0] axi_araddr,
    output reg axi_arvalid,
    input wire axi_arready,
    input wire [31:0] axi_rdata,
    output reg axi_rready,
    input wire axi_rvalid,
    
    input wire axi_bvalid,
    output reg axi_bready
    
    );
    reg[2:0] cs, ns;
    reg[AWIDTH-1:0] addr;
    reg[31:0] w_data;
    
    parameter IDLE = 3'b000, RD0 = 3'b001, RD1 = 3'b010, RD2 = 3'b011, WR0 = 3'b100, WR1 = 3'b101, VALID = 3'b110; 
    
    always @ * begin
        case (cs)
           IDLE: begin
                ns = IDLE;
                if(reg_wr_req && !reg_rd_req) 
                    ns = WR0;
                else if (reg_rd_req && !reg_wr_req)
                    ns = RD0;
           end
           RD0 : begin
                ns = RD0;
                if (axi_arready)
                    ns = RD1;
           end
           RD1 : begin
                ns = RD1;
                if (axi_rvalid)
                    ns = RD2;
           end
           RD2 : ns = IDLE;
           WR0 : begin
                ns = WR0;
                if (axi_awready)
                    ns = WR1;
                
           end 
           WR1  : begin
                ns = WR1;
                if (axi_wready)
                    ns = VALID;
                
           end
           VALID : begin
                ns = VALID; 
                if (axi_bvalid == 1)
                    ns = IDLE;
           end
           default: begin
                ns = IDLE;
           end
        endcase
        
        
        
    end
    always @ (posedge clk) begin
        if(!rst_n) 
            cs <= IDLE;
        else 
            cs <= ns;
    end
    always @ * begin
        case (cs)
            IDLE: begin
                addr = reg_addr;
                w_data = reg_w_data;
            end
            RD0 : begin       
                axi_awvalid = 0;    
                axi_wvalid = 0;    
   
                axi_araddr = addr;   
                axi_arvalid = 1;    
                axi_rready = 0;
            end   
            RD1 : begin                   
                axi_awvalid = 0;    
                axi_wvalid = 0;         
                
                axi_arvalid = 0;    
                axi_rready = 1;   
            end    
            RD2 : begin                   
                axi_awvalid = 0;    
                axi_wvalid = 0;         
                
                axi_arvalid = 0;    
                axi_rready = 0;   
                reg_r_data = axi_rdata;
            end                     
            WR0 : begin                   
                axi_awaddr = addr;   
                axi_awvalid = 1;    
                axi_wvalid = 0;
   
                axi_arvalid = 0;    
                axi_rready = 0;         
                axi_rready = 0;
            end                      
            WR1 : begin   
                axi_awvalid = 0;    
                axi_wvalid = 1;         
                axi_wdata = w_data;   
                axi_wstrb = 4'b1111;
                
                axi_arvalid = 0;    
                axi_rready = 0;         
                axi_rready = 0;
            end
            VALID : begin 
                axi_bready = 1;
                axi_awvalid = 0; 
                axi_wvalid = 0;
                  
                axi_arvalid = 0; 
                axi_rready = 0;
            end
            default: begin
                axi_bready = 0;
                axi_awvalid = 0; 
                axi_wvalid = 0;
                  
                axi_arvalid = 0; 
                axi_rready = 0;
            end                           
        endcase                           
    end
    
endmodule 
