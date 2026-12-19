`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.12.2026 19:08:35
// Design Name: 
// Module Name: riscvpipe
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




`timescale 1ns / 1ps
// Pipelined RISC-V core: RV32IM + dot4 / dot4a
module riscvpipe(input  logic        clk, reset,
                 output logic [31:0] PCF,
                 input  logic [31:0] InstrF,
                 output logic        MemWriteM,
                 output logic [31:0] ALUResultM, WriteDataM, StoreDataM,
                 output logic [3:0]  ByteEnM,
                 input  logic [31:0] ReadDataM);

  logic [6:0] opD;
  logic [2:0] funct3D, ImmSrcD, funct3M;
  logic       funct7b5D, funct7b0D, MulDivE, DivBusyE, StallE, FlushM;
  logic       DotE;                                        // NEW (Step A)
  logic [2:0] funct3E;
  logic       EqE, LtE, LtuE, PCSrcE, ALUSrcE, JumpRegE, ResultSrcE0;
  logic [1:0] ALUSrcAE, ResultSrcW;
  logic [3:0] ALUControlE;
  logic       RegWriteM, RegWriteW;
  logic       StallF, StallD, FlushD, FlushE;
  logic [1:0] ForwardAE, ForwardBE;
  logic [1:0] ForwardCE;                                   // NEW (Step B)
  logic       AccD;                                        // NEW (Step B)
  logic [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW;
  logic [4:0] RdD;                                         // NEW (Step B)

  controller c(.clk(clk), .reset(reset),
               .opD(opD), .funct3D(funct3D), .funct7b5D(funct7b5D), .funct7b0D(funct7b0D),
               .StallE(StallE), .FlushM(FlushM), .MulDivE(MulDivE), .funct3E(funct3E),
               .DotE(DotE),                                // NEW (Step A)
               .AccD(AccD),                                // NEW (Step B)
               .ImmSrcD(ImmSrcD),
               .FlushE(FlushE), .EqE(EqE), .LtE(LtE), .LtuE(LtuE), .PCSrcE(PCSrcE),
               .ALUControlE(ALUControlE), .ALUSrcE(ALUSrcE), .ALUSrcAE(ALUSrcAE),
               .JumpRegE(JumpRegE), .ResultSrcE0(ResultSrcE0),
               .MemWriteM(MemWriteM), .funct3M(funct3M), .RegWriteM(RegWriteM),
               .RegWriteW(RegWriteW), .ResultSrcW(ResultSrcW));

  datapath dp(.clk(clk), .reset(reset),
              .StallF(StallF), .PCF(PCF), .InstrF(InstrF),
              .StallD(StallD), .FlushD(FlushD), .ImmSrcD(ImmSrcD),
              .opD(opD), .funct3D(funct3D), .funct7b5D(funct7b5D), .funct7b0D(funct7b0D),
              .FlushE(FlushE), .StallE(StallE), .FlushM(FlushM), .MulDivE(MulDivE),
              .funct3E(funct3E), .DivBusyE(DivBusyE),
              .DotE(DotE),                                 // NEW (Step A)
              .ForwardAE(ForwardAE), .ForwardBE(ForwardBE),
              .ForwardCE(ForwardCE),                       // NEW (Step B)
              .PCSrcE(PCSrcE), .ALUControlE(ALUControlE), .ALUSrcE(ALUSrcE),
              .ALUSrcAE(ALUSrcAE), .JumpRegE(JumpRegE),
              .EqE(EqE), .LtE(LtE), .LtuE(LtuE),
              .funct3M(funct3M), .ALUResultM(ALUResultM), .WriteDataM(WriteDataM),
              .StoreDataM(StoreDataM), .ByteEnM(ByteEnM), .ReadDataM(ReadDataM),
              .RegWriteW(RegWriteW), .ResultSrcW(ResultSrcW),
              .Rs1D(Rs1D), .Rs2D(Rs2D), .Rs1E(Rs1E), .Rs2E(Rs2E),
              .RdD(RdD),                                   // NEW (Step B)
              .RdE(RdE), .RdM(RdM), .RdW(RdW));

  hazard hu(.Rs1D(Rs1D), .Rs2D(Rs2D), .Rs1E(Rs1E), .Rs2E(Rs2E),
            .RdE(RdE), .RdM(RdM), .RdW(RdW),
            .RdD(RdD), .AccD(AccD),                        // NEW (Step B)
            .DivBusyE(DivBusyE), .PCSrcE(PCSrcE), .ResultSrcE0(ResultSrcE0),
            .RegWriteM(RegWriteM), .RegWriteW(RegWriteW),
            .ForwardAE(ForwardAE), .ForwardBE(ForwardBE),
            .ForwardCE(ForwardCE),                         // NEW (Step B)
            .StallF(StallF), .StallD(StallD), .FlushD(FlushD), .FlushE(FlushE),
            .StallE(StallE), .FlushM(FlushM));
endmodule