`timescale 1ns / 1ps
// Step 1 check: the book-style top, but with the new BLOCK-RAM imem/dmem.
// Run the old tests with the old testbench (tb.sv) to prove the core still works.
module top(input  logic        clk, reset,
           output logic [31:0] WriteData, DataAdr,
           output logic        MemWrite);
  logic [31:0] PCF, InstrF, ReadDataM, StoreDataM;
  logic [3:0]  ByteEnM;
  riscvpipe rvpipe(clk, reset, PCF, InstrF, MemWrite, DataAdr, WriteData,
                   StoreDataM, ByteEnM, ReadDataM);
  imem imemm(clk, PCF, InstrF);                                  // SOC: now has clk
  dmem dmemm(clk, MemWrite, ByteEnM, DataAdr, StoreDataM, ReadDataM);
endmodule
