`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 09/11/2024 02:34:36 PM
// Design Name: 
// Module Name: laser_charging_enable
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module laser_charging_enable
(
  input       wire       ssync_sel,    // 0: probe, 1: main
  input       wire       ssync,        // S_SYNC pulse
  input       wire       laser_sel,    // this is determined by mirror sweep direction

  input       wire       single_laser_ena,  // only single laser column is enabled if this is high
  input       wire       col_sel,           // take effect when `single_laser_ena == 1`, 
                                            // col_sel = 0 enables left column, otherwise it enables right

  output      wire [1:0] laser_enable       // active low
);

// laser_sel is 0 when mirror sweep left to right, so left laser column is main and right is probe 
// laser_sel is 1 when mirror sweep right to left, so right laser column is main and left is probe

wire ssync_n;
wire [1:0] dynamic_laser_enable_int;
wire [1:0] dynamic_laser_enable;  // laser column switch enable signals
wire [1:0] static_laser_enable;   // single laser column enable signals

assign ssync_n = ~ssync;

// laser for main
assign dynamic_laser_enable_int[0] = ssync_sel == 1 ? ssync_n : 1;

// laser for probe
assign dynamic_laser_enable_int[1] = ssync_sel == 0 ? ssync_n : 1;

// laser_sel == 0, sweep from left to right, left is main, right is probe
assign dynamic_laser_enable[0] = laser_sel == 0 ? dynamic_laser_enable_int[0] : dynamic_laser_enable_int[1];

// laser_sel == 1, sweep from right to left, left is probe, right is main
assign dynamic_laser_enable[1] = laser_sel == 1 ? dynamic_laser_enable_int[0] : dynamic_laser_enable_int[1];

// single column mode
assign static_laser_enable[0] = col_sel == 0 ? ssync_n : 1; // left column
assign static_laser_enable[1] = col_sel == 1 ? ssync_n : 1; // right column

// choose enable signals based on selected laser mode
assign laser_enable = single_laser_ena == 0 ? dynamic_laser_enable : static_laser_enable;

endmodule
