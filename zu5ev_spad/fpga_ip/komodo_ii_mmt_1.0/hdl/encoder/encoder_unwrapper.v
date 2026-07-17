// (c) Copyright 2016-2022 Cepton Technology, Inc. All rights reserved.
// 
// This file contains confidential and proprietary information
// of Cepton Technology, Inc. and is protected under U.S. and
// international copyright and other intellectual property
// laws.
//
//
// File name: encoder_unwrapper.v
// Author: Qiushi Lu
// Date: 01/04/2022


module encoder_unwrp
(
    input wire clk,
    input wire rst_n,
    input wire srst,
    
    input wire invert,
    
    input wire [7:0] input_width,
    input wire signed [15:0] scale_factor, //in 6.2 format
    input wire [3:0] scale_shift,
    
    input wire [11:0] in_data,
    input wire in_vld,
    
    output wire signed [15:0] out_data
);

    reg [11:0] in_data_d;
    
    wire signed [11:0] diff, diff_sign_ext;
    reg signed [15:0] unwrp_reg;
    wire signed [31:0] scaled_data;

    assign diff = in_data - in_data_d;
    assign diff_sign_ext = diff[input_width-1] ? (diff | (12'hFFF << input_width)) : 
                                           (diff & ~(12'hFFF << input_width));   //Sign extension for diff
    assign scaled_data = (unwrp_reg * scale_factor) >>> scale_shift;
    assign out_data = invert ? -scaled_data[15:0] : scaled_data[15:0];

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            in_data_d <= 12'd0;
            unwrp_reg <= 16'd0;
        end
        else if (srst) begin
            in_data_d <= 12'd0;
            unwrp_reg <= 16'd0;
        end
        else if (in_vld) begin
            in_data_d <= in_data;
            unwrp_reg <= unwrp_reg + diff_sign_ext;
        end
        else begin
            in_data_d <= in_data_d;
            unwrp_reg <= unwrp_reg;
        end
    end

endmodule
