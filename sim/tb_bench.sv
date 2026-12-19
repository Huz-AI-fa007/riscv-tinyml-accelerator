`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06.12.2026 23:52:11
// Design Name: 
// Module Name: tb_bench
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

// Benchmark testbench: counts clock cycles between marker stores and prints the digit.
module tb_bench();
  logic clk, reset; logic [31:0] WriteData, DataAdr; logic MemWrite;
  integer cyc = 0, t_start = 0, t_l1 = 0;
  top dut(clk, reset, WriteData, DataAdr, MemWrite);
  initial begin reset <= 1; #22; reset <= 0; end
  always begin clk <= 1; #5; clk <= 0; #5; end
  always @(posedge clk) begin
    cyc <= cyc + 1;
    if (cyc > 500000) begin $display("TIMEOUT"); $finish; end
  end
  always @(negedge clk) if (MemWrite) begin
    case (DataAdr)
      32'h0F0: t_start = cyc;
      32'h0F4: begin t_l1 = cyc; $display("Layer 1 (784->32): %0d cycles", cyc - t_start); end
      32'h0FC: $display("Predicted digit:   %0d", WriteData);
      32'h0F8: $display("Layer 2 + argmax:  %0d cycles   (total %0d cycles)", cyc - t_l1, cyc - t_start);
      32'd100: if (WriteData == 25) begin $display("Simulation succeeded (outputs match the Python model)"); $finish; end
      32'd104: begin $display("Simulation FAILED: check %0d", WriteData); $finish; end
      default: ;
    endcase
  end
endmodule
