`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 17:49:36
// Design Name: 
// Module Name: riscvsingle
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


module riscvsingle(input  logic        clk, reset,
                   output logic [31:0] PC,
                   input  logic [31:0] Instr,
                   output logic        MemWrite,
                   output logic [31:0] ALUResult, WriteData,
                   input  logic [31:0] ReadData);

  logic       ALUSrc, RegWrite, Jump, JumpReg, PCSrc;
  logic       Eq, Lt, Ltu;
  logic [1:0] ResultSrc, ALUSrcA;
  logic [2:0] ImmSrc;
  logic [3:0] ALUControl;

  controller c(.op(Instr[6:0]), .funct3(Instr[14:12]), .funct7b5(Instr[30]),
               .Eq(Eq), .Lt(Lt), .Ltu(Ltu),
               .ResultSrc(ResultSrc), .MemWrite(MemWrite), .PCSrc(PCSrc),
               .ALUSrc(ALUSrc), .RegWrite(RegWrite), .Jump(Jump),
               .ImmSrc(ImmSrc), .ALUControl(ALUControl),
               .ALUSrcA(ALUSrcA), .JumpReg(JumpReg));

  datapath dp(.clk(clk), .reset(reset),
              .ResultSrc(ResultSrc), .PCSrc(PCSrc), .ALUSrc(ALUSrc),
              .RegWrite(RegWrite), .ImmSrc(ImmSrc), .ALUControl(ALUControl),
              .Eq(Eq), .Lt(Lt), .Ltu(Ltu),
              .PC(PC), .Instr(Instr),
              .ALUResult(ALUResult), .WriteData(WriteData), .ReadData(ReadData),
              .ALUSrcA(ALUSrcA), .JumpReg(JumpReg));
endmodule