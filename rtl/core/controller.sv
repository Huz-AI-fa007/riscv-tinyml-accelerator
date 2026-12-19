`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 00:36:10
// Design Name: 
// Module Name: controller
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

//pipelined controller 

module controller // Decode stage
                  (input clk,reset,
                  input  logic [6:0] opD,
                  input  logic [2:0] funct3D,
                  input  logic  funct7b5D,funct7b0D,
                
                  output logic [2:0] ImmSrcD,
                  // Execute stage
                  input  logic  FlushE,
                  input  logic  EqE, LtE, LtuE,
                  output logic PCSrcE,
                  output logic [3:0] ALUControlE,
                  output logic ALUSrcE,
                  output logic [1:0] ALUSrcAE,
                  output logic JumpRegE,
                  output logic MulDivE,
                  output logic [2:0] funct3E,
                  output logic  ResultSrcE0, // 1 = load in Execute (for hazard unit)
                  input  logic StallE, FlushM,
                  output logic DotE,
                  output logic AccD,
                  // Memory stage
                  output logic MemWriteM,
                  output logic [2:0] funct3M,
                  output logic RegWriteM,
                  // Writeback stage
                  output logic  RegWriteW,
                  output logic [1:0] ResultSrcW);
                  
//decode stage 
logic DotD;
assign DotD = (opD == 7'b0001011);
assign AccD = DotD & (funct3D == 3'b001);
logic RegWriteD, MemWriteD, JumpD, BranchD, ALUSrcD, JumpRegD;
logic [1:0] ResultSrcD, ALUSrcAD, ALUOpD;
logic [3:0] ALUControlD;

maindec md(.op(opD), .ResultSrc(ResultSrcD), .MemWrite(MemWriteD),
             .Branch(BranchD), .ALUSrc(ALUSrcD), .RegWrite(RegWriteD),
             .Jump(JumpD), .ImmSrc(ImmSrcD), .ALUSrcA(ALUSrcAD),
             .ALUOp(ALUOpD), .JumpReg(JumpRegD));
  aludec  ad(opD[5], funct3D, funct7b5D, ALUOpD, ALUControlD);
  
  //decode /execute stage register (17 bits of control) this 17 comes from the sum of bits going to next stage  
logic RegWriteE, MemWriteE, JumpE, BranchE;
logic [1:0] ResultSrcE;
logic MulDivD;
assign MulDivD = (opD == 7'b0110011)&funct7b0D; 

flopenrc #(19) regE(clk, reset, FlushE, ~StallE,
  {RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD, ALUControlD, ALUSrcD, ALUSrcAD, JumpRegD, funct3D, MulDivD, DotD},
  {RegWriteE, ResultSrcE, MemWriteE, JumpE, BranchE, ALUControlE, ALUSrcE, ALUSrcAE, JumpRegE, funct3E, MulDivE, DotE});


//execute stage 
logic TakenE;
  always_comb
    case (funct3E)
      3'b000:  TakenE =  EqE;   // beq
      3'b001:  TakenE = ~EqE;   // bne
      3'b100:  TakenE =  LtE;   // blt
      3'b101:  TakenE = ~LtE;   // bge
      3'b110:  TakenE =  LtuE;  // bltu
      3'b111:  TakenE = ~LtuE;  // bgeu
      default: TakenE = 1'b0;
    endcase
  assign PCSrcE = (BranchE & TakenE) |JumpE;
  assign ResultSrcE0= ResultSrcE[0];
  
  //ex memm register 7 bit control 
  logic [1:0] ResultSrcM;
floprc #(7) regM(clk, reset, FlushM,
  {RegWriteE, ResultSrcE, MemWriteE, funct3E},
  {RegWriteM, ResultSrcM, MemWriteM, funct3M});
    
  //mem /wb register 3 bit control 
  flopr #(3) regW(clk, reset,
    {RegWriteM, ResultSrcM},
    {RegWriteW, ResultSrcW});
endmodule
