`timescale 1ns / 1ps
// Simulation stand-in for the Clocking Wizard IP (ONLY for Icarus; Vivado uses the real IP).
module clk_wiz_0(input logic clk_in1, reset, output logic clk_out1, locked);
  logic [1:0] div = 0; int n = 0;
  always @(posedge clk_in1) begin div <= div + 1; if (n < 40) n <= n + 1; end
  assign clk_out1 = div[1];          // 100 MHz / 4 = 25 MHz
  assign locked   = (n >= 40);
endmodule
