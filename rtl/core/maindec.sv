`timescale 1ns / 1ps


//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 14:32:46
// Design Name: 
// Module Name: maindec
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


module maindec(
    input wire  logic [6:0] op,
    output logic [1:0] ResultSrc,
    output logic MemWrite,
    output logic Branch,ALUSrc,
    output logic RegWrite ,Jump,
    output logic [2:0] ImmSrc,
    output logic [1:0]ALUSrcA,//added this for 3 types of commands like normal ,auipc,lui
    output logic [1:0] ALUOp,
    output logic JumpReg
    );
    
logic [14:0] controls;

assign {RegWrite, ImmSrc, ALUSrcA, ALUSrc, MemWrite,
        ResultSrc, Branch, ALUOp, Jump, JumpReg} = controls;
// RegW_ImmSrc_SrcA_ALUSrc_MemW_ResSrc_Br_ALUOp_Jump_JReg

always_comb
    case(op)
    // RegW_ImmSrc_ALUSrcA_ALUSrc_MemW_ResSrc_Br_ALUOp_Jump_JReg
    7'b0000011: controls = 15'b1_000_00_1_0_01_0_00_0_0; // lw (and lb/lh/lbu/lhu)
    7'b0100011: controls = 15'b0_001_00_1_1_00_0_00_0_0; // sw (and sb/sh)
    7'b0110011: controls = 15'b1_000_00_0_0_00_0_10_0_0; // R-type
    7'b1100011: controls = 15'b0_010_00_0_0_00_1_01_0_0; // all branches
    7'b0010011: controls = 15'b1_000_00_1_0_00_0_10_0_0; // I-type ALU
    7'b1101111: controls = 15'b1_011_00_0_0_10_0_00_1_0; // jal
    7'b1100111: controls = 15'b1_000_00_1_0_10_0_00_1_1; // jalr
    7'b0110111: controls = 15'b1_100_10_1_0_00_0_00_0_0; // lui   (0 + imm)
    7'b0010111: controls = 15'b1_100_01_1_0_00_0_00_0_0; // auipc (PC + imm)
    7'b0001011: controls = 15'b1_000_00_0_0_00_0_00_0_0; // custom-0: dot4 / dot4a 
    default:controls=15'b0;//keeping deffault as zero as when pipelining after the flush all registers should be 0 for clean bubble to pass 
    
  endcase
    
   
    
endmodule

