`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07.12.2026 18:10:38
// Design Name: 
// Module Name: tb_soc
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
// Testbench for soc_top: runs board_test, then "presses" the buttons.
// Switches = 0x0C05 -> a = 12, b = 5.
module tb_soc();
  logic clk100 = 0, btnC = 0, btnU = 0, btnL = 0, btnR = 0, btnD = 0;
  logic [15:0] sw = 16'h0C05, led;
  logic [6:0] seg; logic [3:0] an; logic dp;
  int errors = 0;

  soc_top dut(.*);
  always #5 clk100 = ~clk100;                     // 100 MHz board clock

  task automatic check(string what, logic [15:0] want);
    if (dut.segval !== want) begin
      $display("FAIL %-22s 7-seg = %h, expected %h", what, dut.segval, want); errors++;
    end else $display("ok   %-22s 7-seg = %h", what, dut.segval);
  endtask

  task automatic press(input int which);          // 0 = U, 1 = L, 2 = R, 3 = D
    {btnD, btnR, btnL, btnU} = 4'b0001 << which;  // hold the button for 10 us (a real press is ~100 ms)
    #10000; {btnD, btnR, btnL, btnU} = 4'b0000;
    #10000;                                       // let the loop run a few times
  endtask

  // reads the real seg/an pins: waits until each digit has been lit once
  function automatic logic [3:0] unseg(logic [6:0] s);
    logic [6:0] on; on = ~s;                       // active low -> 1 = lit
    case (on)
      7'b0111111: return 4'h0; 7'b0000110: return 4'h1; 7'b1011011: return 4'h2;
      7'b1001111: return 4'h3; 7'b1100110: return 4'h4; 7'b1101101: return 4'h5;
      7'b1111101: return 4'h6; 7'b0000111: return 4'h7; 7'b1111111: return 4'h8;
      7'b1101111: return 4'h9; 7'b1110111: return 4'hA; 7'b1111100: return 4'hB;
      7'b0111001: return 4'hC; 7'b1011110: return 4'hD; 7'b1111001: return 4'hE;
      default:    return 4'hF;
    endcase
  endfunction
  task automatic check_pins(logic [15:0] want);
    logic [15:0] seen; logic [3:0] got = 0;
    while (got != 4'b1111) begin
      @(an); #100;
      for (int d = 0; d < 4; d++)
        if (an == ~(4'b0001 << d)) begin seen[4*d +: 4] = unseg(seg); got[d] = 1; end
    end
    if (seen !== want) begin $display("FAIL display pins show %h, expected %h", seen, want); errors++; end
    else $display("ok   display pins (an/seg) show %h", seen);
  endtask

  initial begin
    #100000;                                      // 100 us: MMCM lock + self-test (~150 instructions)
    check("self-test", 16'h600D);
    if (led !== sw) begin $display("FAIL LEDs = %h, switches = %h", led, sw); errors++; end
    else $display("ok   LEDs follow switches = %h", led);
    check_pins(16'h600D);                         // decode the multiplexed digits
    press(0); check("btnU  a*b = 12*5", 16'h003C);
    press(1); check("btnL  a/b, a%b", 16'h0202);
    press(2); check("btnR  a+b", 16'h0011);
    press(3); check("btnD  seconds", 16'h0000);
    sw = 16'h0C00; #10000;
    press(1); check("btnL  b = 0 (x/0)", 16'hFF0C);
    sw = 16'hFFFF; #10000;
    press(0); check("btnU  255*255", 16'hFE01);
    if (errors == 0) $display("SOC TEST PASSED");
    else             $display("SOC TEST FAILED (%0d errors)", errors);
    $finish;
  end
endmodule
