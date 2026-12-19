`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.12.2026 22:41:45
// Design Name: 
// Module Name: hazard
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


module hazard(input logic [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,RdD,
              input logic AccD,
              input logic DivBusyE,
              input logic PCSrcE, ResultSrcE0, RegWriteM, RegWriteW,
              output logic[1:0] ForwardAE, ForwardBE,ForwardCE,
              
              output logic StallF, StallD, FlushD, FlushE,StallE,FlushM//stallE and flushM added so that while dividing it stays in execute for 34 cyclles and it doesn't write the same shit again and again in memory 
    );
    
//forwarding
always_comb begin
 ForwardAE = 2'b00;
 ForwardBE = 2'b00;
 ForwardCE =2'b00;
   if(Rs1E != 5'b0) begin
   if ((Rs1E == RdM) & RegWriteM) ForwardAE = 2'b10;
      else if ((Rs1E == RdW) & RegWriteW) ForwardAE = 2'b01;
    end
    if (Rs2E != 5'b0) begin
      if((Rs2E == RdM) & RegWriteM) ForwardBE = 2'b10;
      else if ((Rs2E == RdW) & RegWriteW) ForwardBE = 2'b01;
    end
  
   if (RdE != 5'b0) begin                 // NEW: dot4a's 3rd source is rd itself
      if      ((RdE == RdM) & RegWriteM) ForwardCE = 2'b10;
      else if ((RdE == RdW) & RegWriteW) ForwardCE = 2'b01;
    end
  end
  
//stall when a load is in execute and instruction is in decode we need to stall for one cycle 
logic lwStall;
assign lwStall = ResultSrcE0 & ((Rs1D == RdE) | (Rs2D == RdE) | (AccD & (RdD == RdE)));
assign StallF  = lwStall | DivBusyE;
assign StallD  = lwStall | DivBusyE;
assign StallE = DivBusyE;
assign FlushM = DivBusyE;

//control hazard 
assign FlushD  = PCSrcE;
assign FlushE  = (lwStall | PCSrcE)&(~DivBusyE);



endmodule
