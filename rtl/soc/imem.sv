`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 17:14:20
// Design Name: 
// Module Name: imem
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


module imem(input  logic        clk,
            input  logic [31:0] a,
            output logic [31:0] rd);
  (* ram_style = "block" *) logic [31:0] RAM [0:1023];     // 4 KB
   initial $readmemh("uart_mnist.mem", RAM);
  always_ff @(negedge clk)
    rd <= RAM[a[11:2]];                                      // synchronous read on the falling edge
endmodule
