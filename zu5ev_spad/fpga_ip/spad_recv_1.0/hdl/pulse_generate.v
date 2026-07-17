`timescale 1ns / 1ps

// parameterized pulse generator
module pulse_generate
#(
  parameter PWIDTH=8
)
(
  input  wire clk,
  input  wire rst_n,
  input  wire g_enable,
  output wire g_output
);
    reg [PWIDTH:0] ps_out_sr;
    reg ps_out_r;

    wire g_ps_wip, transition_e1, transition_e2;

    assign g_ps_wip = |ps_out_sr;
    assign g_output = ps_out_r;
    assign transition_e1 = ps_out_sr[0]; // -- rise edge
    assign transition_e2 = ps_out_sr[PWIDTH]; // -- fall edge

    always @(posedge clk)
    begin
      if (!rst_n) begin
        ps_out_sr <= {{PWIDTH+1{1'b0}}};
        ps_out_r <= 1'b0;
      end else begin
        if (g_enable && !g_ps_wip)
          ps_out_sr <= {{PWIDTH{1'b0}}, 1'b1};
        else
          ps_out_sr <= {ps_out_sr[PWIDTH-1:0], 1'b0};

        ps_out_r <= transition_e1 ? 1'b1 :
                    transition_e2 ? 1'b0 : ps_out_r;
      end
    end

endmodule