`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 17:33:10
// Design Name: 
// Module Name: dmem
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


module dmem(input  logic        clk, we,
            input  logic [3:0]  be,
            input  logic [31:0] a, wd,
            output logic [31:0] rd);
  (* ram_style = "block" *) logic [31:0] RAM [0:16383];     // 64 KB
   initial $readmemh("mnist_dmem.mem", RAM);
  always_ff @(negedge clk) begin
    for (int i = 0; i < 4; i++)
      if (we & be[i]) RAM[a[15:2]][8*i +: 8] <= wd[8*i +: 8];
    rd <= RAM[a[15:2]];                                      // read-first
    
  end
endmodule
