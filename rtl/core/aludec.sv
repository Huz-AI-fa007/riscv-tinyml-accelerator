`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 14:55:36
// Design Name: 
// Module Name: aludec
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


module aludec(input  logic       opb5,
              input  logic [2:0] funct3,
              input  logic       funct7b5,
              input  logic [1:0] ALUOp,
              output logic [3:0] ALUControl);

  logic RtypeSub;
  assign RtypeSub = funct7b5 & opb5;   // sub only for R-type

  always_comb
    case (ALUOp)
      2'b00: ALUControl = 4'b0000;   // add  (lw, sw, jal)
      2'b01: ALUControl = 4'b0001; // sub  (beq)
      default: case (funct3)
        3'b000: ALUControl = RtypeSub ? 4'b0001 : 4'b0000; // sub / add, addi
        3'b001: ALUControl = 4'b0110;                      // sll, slli
        3'b010: ALUControl = 4'b0101;                      // slt, slti
        3'b011: ALUControl = 4'b1001;                      // sltu, sltiu
        3'b100: ALUControl = 4'b0100;                      // xor, xori
        3'b101: ALUControl = funct7b5 ? 4'b1000 : 4'b0111; // sra/srai : srl/srli
        3'b110: ALUControl = 4'b0011;                      // or, ori
        3'b111: ALUControl = 4'b0010;                      // and, andi
        default: ALUControl = 4'bxxxx;
      endcase
    endcase
endmodule
