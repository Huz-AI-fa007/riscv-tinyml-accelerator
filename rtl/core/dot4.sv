`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06.12.2026 01:35:42
// Design Name: 
// Module Name: dot4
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


// dot4 unit,
//   y = a.b0*b.b0 + a.b1*b.b1 + a.b2*b.b2 + a.b3*b.b3   (every byte read as signed int8)
module dot4(input  logic [31:0] a, b,acc,
            input logic acc_en,
            output logic [31:0] y);
logic signed [7:0]  a0, a1, a2, a3, b0, b1, b2, b3;
logic signed [15:0] p0, p1, p2, p3; // int8 x int8 fits in 16 bits
logic signed [31:0] sum;  // 4 products need 18 bits -> use 32
assign {a3, a2, a1, a0} = a;// byte 0 = bits [7:0]
assign {b3, b2, b1, b0} = b;
assign p0 = a0 * b0; // both operands signed -> signed multiply
assign p1 = a1 * b1;
assign p2 = a2 * b2;
assign p3 = a3 * b3;
assign sum = p0 + p1 + p2 + p3;// all signed -> each p is sign-extended to 32 bits
assign y = sum + (acc_en ? acc : 32'b0); 
endmodule
