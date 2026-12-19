`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 16:33:54
// Design Name: 
// Module Name: alu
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


module alu(input  logic [31:0] a, b,
           input  logic [3:0]  alucontrol,
           output logic [31:0] result,
           output logic eq, lt,ltu);

  logic [31:0] sum;
  logic        overflow;

  // add or subtract with one adder: a - b = a + ~b + 1
  assign sum = a + (alucontrol[0] ? ~b : b) + alucontrol[0];

  // signed overflow: a and b' had the same sign, sum's sign differs
  assign overflow = ~(a[31] ^ b[31] ^ alucontrol[0]) & (a[31] ^ sum[31])
                    & ~alucontrol[1];

  always_comb
    case (alucontrol)
      4'b0000:  result = sum;                     // add
      4'b0001:  result = sum;                     // sub
      4'b0010:  result = a & b;                   // and
      4'b0011:  result = a | b;                   // or
      4'b0101:  result = {31'b0, sum[31] ^ overflow}; // slt
      4'b0100: result = a ^ b;                    // xor
      4'b0110: result = a << b[4:0];              // sll
      4'b0111: result = a >> b[4:0];              // srl
      4'b1000: result = $signed(a) >>> b[4:0];    // sra
      4'b1001: result = {31'b0, a < b};           // sltu
      default: result = 32'b0;
    endcase

assign  eq =(a==b);
assign lt=($signed(a)<$signed(b));
assign ltu=(a<b);

endmodule
