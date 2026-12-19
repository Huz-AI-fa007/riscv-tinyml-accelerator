`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 16:55:34
// Design Name: 
// Module Name: regfile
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


module regfile(
    input clk,we3,
    input logic [4:0]a1,a2,a3,a4,
    input logic [31:0] wd3,
    output logic [31:0]rd1,rd2,rd4
    );
    
    logic[31:0]rf[31:0];//32 registers 32 bit each 
    //read at clock when we3 is high 
    always_ff@(negedge clk)//so that write in the first half cycle and read in the next 
        if(we3) rf[a3] <=wd3;
        
        
    //read combinational
    assign rd1 = (a1 != 0) ? rf[a1] : 32'b0;
    assign rd2 = (a2 != 0) ? rf[a2] : 32'b0;
    assign rd4 = (a4 != 0) ? rf[a4] : 32'b0; // for the dot4a thing 
    
endmodule
