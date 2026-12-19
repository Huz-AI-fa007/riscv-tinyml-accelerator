`timescale 1ns / 1ps
// Basys 3 top level. The core (riscvpipe) is UNCHANGED.
// UART stage: two new ports RsRx / RsTx, passed straight to mmio.
module soc_top(input  logic        clk100,      // 100 MHz board oscillator (W5)
               input  logic        btnC,        // reset button
               input  logic        btnU, btnL, btnR, btnD,
               input  logic [15:0] sw,
               output logic [15:0] led,
               output logic [6:0]  seg,
               output logic [3:0]  an,
               output logic        dp,
               input  logic        RsRx,        // NEW: UART from the PC (B18)
               output logic        RsTx);       // NEW: UART to the PC   (A18)

  // ---- clock: MMCM (Clocking Wizard IP) makes 25 MHz from 100 MHz ----
  logic clk, locked;
  clk_wiz_0 cw(.clk_in1(clk100), .clk_out1(clk), .reset(1'b0), .locked(locked));

  // ---- reset: held while MMCM not locked or btnC pressed; released synchronously ----
  logic [1:0] rst_sync;
  logic       reset;
  always_ff @(posedge clk, posedge btnC)
    if (btnC) rst_sync <= 2'b11;
    else      rst_sync <= {rst_sync[0], ~locked};
  assign reset = rst_sync[1];

  // ---- core ----
  logic [31:0] PCF, InstrF, ALUResultM, WriteDataM, StoreDataM, ReadDataM;
  logic [31:0] RamRD, IoRD;
  logic [3:0]  ByteEnM;
  logic        MemWriteM;
  riscvpipe cpu(clk, reset, PCF, InstrF, MemWriteM, ALUResultM, WriteDataM,
                StoreDataM, ByteEnM, ReadDataM);

  imem im(clk, PCF, InstrF);

  // ---- address decoder: bit 31 picks RAM (0) or I/O (1) ----
  logic isIO;
  assign isIO = ALUResultM[31];

  dmem dm(clk, MemWriteM & ~isIO, ByteEnM, ALUResultM, StoreDataM, RamRD);

  logic [15:0] segval;
  mmio io(clk, reset, MemWriteM & isIO, ALUResultM, StoreDataM, IoRD,
          sw, {btnD, btnR, btnL, btnU}, led, segval,
          RsRx, RsTx);                          // NEW: last two arguments -> mmio rx, tx

  assign ReadDataM = isIO ? IoRD : RamRD;

  sevenseg ss(clk, reset, segval, seg, an, dp);
endmodule
