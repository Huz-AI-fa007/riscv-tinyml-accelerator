`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 15:10:41
// Design Name: 
// Module Name: datapath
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

// pipelined into 5 stages 
// Fetch | IF/ID | Decode | ID/EX | Execute | EX/MEM | Memory | MEM/WB | Writeback
module datapath(input  logic clk, reset,
                // Fetch
                input  logic  StallF,
                output logic [31:0] PCF,
                input  logic [31:0] InstrF,
                // Decode
                input  logic StallD, FlushD,
                input  logic [2:0] ImmSrcD,
                output logic [6:0] opD,
                output logic [2:0] funct3D,
                output logic funct7b5D,funct7b0D,
                // Execute
                input  logic FlushE, StallE, FlushM, MulDivE,DotE,
                input  logic [2:0]funct3E,
                output logic DivBusyE, 
                input  logic [1:0] ForwardAE, ForwardBE,ForwardCE,
                input  logic  PCSrcE,
                input  logic [3:0]ALUControlE,
                input  logic  ALUSrcE,
                input  logic [1:0]  ALUSrcAE,
                input  logic JumpRegE,
                output logic EqE, LtE, LtuE,
                // Memory
                input  logic[2:0] funct3M,
                output logic[31:0] ALUResultM, WriteDataM, StoreDataM,
                output logic[3:0] ByteEnM,
                input  logic[31:0]ReadDataM,
                // Writeback
                input  logic RegWriteW,
                input  logic [1:0] ResultSrcW,
                // to the hazard unit
                output logic [4:0]  Rs1D, Rs2D, RdD, Rs1E, Rs2E, RdE, RdM, RdW);
    
//fetch stage 
logic [31:0] PCNextF, PCPlus4F, PCTargetE;
mux2 #(32) pcmux(PCPlus4F, PCTargetE, PCSrcE, PCNextF);
flopenr #(32) pcreg(clk, reset, ~StallF, PCNextF, PCF);
adder pcadd4(PCF, 32'd4, PCPlus4F);

//fetcch stage and decode stage register 
logic [31:0] InstrD, PCD, PCPlus4D;
  flopenrc #(96) regD(clk, reset, FlushD, ~StallD,
                      {InstrF, PCF, PCPlus4F},
                      {InstrD, PCD, PCPlus4D});
//decode stage 
logic [31:0] RD1D, RD2D,RD4D, ImmExtD, ResultW;
assign opD  = InstrD[6:0];
assign funct3D = InstrD[14:12];
assign funct7b5D = InstrD[30];
assign funct7b0D =InstrD[25];// for M extension 
assign Rs1D = InstrD[19:15];
assign Rs2D= InstrD[24:20];
assign RdD = InstrD[11:7];
regfile rf(clk, RegWriteW, Rs1D, Rs2D, RdW, RdD, ResultW, RD1D, RD2D, RD4D);
extend  ext(InstrD[31:7], ImmSrcD, ImmExtD);

//decode execute stage register (here no need of stalling)
logic [31:0] RD1E, RD2E,RD4E, PCE, ImmExtE, PCPlus4E;
flopenrc #(207) regE(clk, reset, FlushE, ~StallE,
                     {RD1D, RD2D, RD4D, PCD, Rs1D, Rs2D, RdD, ImmExtD, PCPlus4D},
                     {RD1E, RD2E, RD4E, PCE, Rs1E, Rs2E, RdE, ImmExtE, PCPlus4E});
//execute stage 
logic [31:0] FwdAE, WriteDataE, SrcAE, SrcBE, ALUResultE, PCTargetBrE;
logic[31:0]DotResultE;
logic [31:0] AccE;
logic [31:0] MDResultE, ExResultE;
mux3 #(32) fcemux(RD4E, ResultW, ALUResultM, ForwardCE, AccE);  
dot4 dot(SrcAE, SrcBE, AccE, funct3E[0], DotResultE);  
mux3 #(32) faemux(RD1E, ResultW, ALUResultM, ForwardAE, FwdAE);       // forwarding A
mux3 #(32) fbemux(RD2E, ResultW, ALUResultM, ForwardBE, WriteDataE);  // forwarding B
mux3 #(32) srcamux(FwdAE, PCE, 32'b0, ALUSrcAE, SrcAE);               // rs1 / PC (auipc) / 0 (lui)
mux2 #(32) srcbmux(WriteDataE, ImmExtE, ALUSrcE, SrcBE);
mux3 #(32) exresmux(ALUResultE, MDResultE, DotResultE, {DotE, MulDivE}, ExResultE);//so that the alu result ,multdiv,and dot4 we can select output based on it 
alu  alu(SrcAE, SrcBE, ALUControlE, ALUResultE, EqE, LtE, LtuE);
adder branchadd(PCE, ImmExtE, PCTargetBrE);
assign PCTargetE = JumpRegE ? (ALUResultE & ~32'd1) : PCTargetBrE;   // jalr : branch/jal

//ex mem register 
//the unit and the result mux

         // stays 0 in Step A, hazard unit uses it in Step B
muldiv md(clk, reset, MulDivE, funct3E, SrcAE, SrcBE, MDResultE, DivBusyE);

logic [31:0] PCPlus4M;
floprc #(101) regM(clk, reset, FlushM,
                   {ExResultE, WriteDataE, RdE, PCPlus4E},
                   {ALUResultM, WriteDataM, RdM, PCPlus4M});
                    
//Memory
// store align (was in top.sv): byte enables + replicated store data
always_comb
  case (funct3M)
    3'b000:  begin ByteEnM = 4'b0001 << ALUResultM[1:0];        StoreDataM = {4{WriteDataM[7:0]}};  end // sb
    3'b001:  begin ByteEnM = ALUResultM[1] ? 4'b1100 : 4'b0011; StoreDataM = {2{WriteDataM[15:0]}}; end // sh
    default: begin ByteEnM = 4'b1111;                           StoreDataM = WriteDataM;            end // sw
  endcase
// load extend (was in datapath.sv): pick byte/half, then sign- or zero-extend
logic [31:0] shiftedM, LoadDataM;
assign shiftedM = ReadDataM >> (8 * ALUResultM[1:0]);
 always_comb
   case (funct3M)
    3'b000:  LoadDataM = {{24{shiftedM[7]}},  shiftedM[7:0]};   // lb
    3'b001:  LoadDataM = {{16{shiftedM[15]}}, shiftedM[15:0]};  // lh
    3'b100:  LoadDataM = {24'b0, shiftedM[7:0]};                // lbu
   3'b101:  LoadDataM = {16'b0, shiftedM[15:0]};               // lhu
    default: LoadDataM = ReadDataM;                             // lw
  endcase
  
  //memory write back register 
logic [31:0] ALUResultW, ReadDataW, PCPlus4W;
flopr #(101) regW(clk, reset,
                  {ALUResultM, LoadDataM, RdM, PCPlus4M},
                  {ALUResultW, ReadDataW, RdW, PCPlus4W});
                  
//writeback 
mux3 #(32) resultmux(ALUResultW, ReadDataW, PCPlus4W, ResultSrcW, ResultW);
endmodule
