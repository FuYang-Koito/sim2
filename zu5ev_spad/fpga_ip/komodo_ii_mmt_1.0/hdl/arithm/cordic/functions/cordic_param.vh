`ifndef __CORDIC_PARAM_VH_
`define __CORDIC_PARAM_VH_

parameter [(18*16-1):0] ARCTAN = {18'h00005,
                                  18'h0000A,
                                  18'h00014,
                                  18'h00029,
                                  18'h00051,
                                  18'h000A3,
                                  18'h00146,
                                  18'h0028C,
                                  18'h00518,
                                  18'h00A2F,
                                  18'h0145D,
                                  18'h028B1,
                                  18'h05111,
                                  18'h09FB4,
                                  18'h12E40,
                                  18'h20000};

parameter signed [16:0] K15 = 17'd39797;

parameter [19:0] PI = 20'h7FFFF;
parameter [19:0] HLF_PI = 20'h40000;

`endif
