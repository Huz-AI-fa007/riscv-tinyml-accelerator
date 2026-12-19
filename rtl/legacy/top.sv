`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 17:09:39
// Design Name: 
// Module Name: top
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
// Top level: pipelined core + instruction memory + data memory.
// Port list is unchanged, so the book's testbench works as-is.
// WriteData/DataAdr/MemWrite are now the MEMORY-stage signals (that's when the store happens).
module top(input  logic clk, reset,
           output logic [31:0] WriteData, DataAdr,
           output logic MemWrite);

  logic [31:0] PCF, InstrF, ReadDataM, StoreDataM;
  logic [3:0]  ByteEnM;
  
  riscvpipe rvpipe(clk, reset, PCF, InstrF, MemWrite, DataAdr, WriteData,
                   StoreDataM, ByteEnM, ReadDataM);
  imem imemm(PCF, InstrF);
  dmem dmem(clk, MemWrite, ByteEnM, DataAdr, StoreDataM, ReadDataM);
endmodule
