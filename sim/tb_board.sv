`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08.12.2026 00:34:45
// Design Name: 
// Module Name: tb_board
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


// Testbench for soc_top running mnist_board: flips the switches like you will on the board
// and checks the 7-segment value and the LEDs for every stored image.
// Needs about 100 ms of simulated time: in Vivado use "run all".
module tb_board();
  logic clk100 = 0, btnC = 0, btnU = 0, btnL = 0, btnR = 0, btnD = 0;
  logic [15:0] sw = 16'h8000, led;
  logic [6:0] seg; logic [3:0] an; logic dp;
  int errors = 0, us_acc = 0, us_sw = 0;

  soc_top dut(.*);
  always #5 clk100 = ~clk100;                       // 100 MHz board clock

  // wait for two finished inferences: the first may have started with the OLD switches
  task automatic two_runs();
    repeat (2) @(led[14]);
    #1000;                                          // let the 7-seg store happen
  endtask

  function automatic int bcd(input logic [15:0] v);       // 4 BCD digits -> integer
    return v[15:12]*1000 + v[11:8]*100 + v[7:4]*10 + v[3:0];
  endfunction

  task automatic check_image(input int n, input bit accel);
    int label; logic [15:0] want;
    label = n / 2;                                  // records are stored 0,0,1,1,...,9,9
    sw = {accel, 10'b0, 5'(n)};
    two_runs();
    want = {4'(n / 10), 4'(n % 10), 4'(label), 4'(label)};
    if (dut.segval !== want || led[15] !== 1'b1 || led[9:0] !== (10'b1 << label) || led[13] !== accel) begin
      $display("FAIL image %2d (%s): 7-seg = %h (want %h), LED = %b", n, accel ? "dot4a" : "RV32IM",
               dut.segval, want, led);
      errors++;
    end else
      $display("ok   image %2d (%s): 7-seg = %h -> label %0d, predicted %0d, LED15 (matches Python) = 1",
               n, accel ? "dot4a " : "RV32IM", dut.segval, label, dut.segval[3:0]);
  endtask

  task automatic time_it(input bit accel, output int us);
    btnU = 1; two_runs();
    us = bcd(dut.segval);
    $display("     btnU held (%s): 7-seg = %h -> %0d us = about %0d cycles at 25 MHz",
             accel ? "dot4a " : "RV32IM", dut.segval, us, us * 25);
    btnU = 0; two_runs();
  endtask

  initial begin
    $display("--- accelerator mode (SW15 = 1): all 20 stored images ---");
    for (int n = 0; n < 20; n++) check_image(n, 1);
    time_it(1, us_acc);
    $display("--- plain RV32IM mode (SW15 = 0): 3 images ---");
    check_image(16, 0); check_image(17, 0); check_image(3, 0);
    time_it(0, us_sw);
    if (us_acc < 900 || us_acc > 1300) begin $display("FAIL dot4a time %0d us looks wrong", us_acc); errors++; end
    if (us_sw <= 3 * us_acc)           begin $display("FAIL RV32IM time %0d us is not > 3x slower", us_sw); errors++; end
    $display("speed-up on the board: %0d us / %0d us = %0d.%0d x", us_sw, us_acc,
             us_sw / us_acc, (us_sw * 10 / us_acc) % 10);
    if (errors == 0) $display("BOARD MNIST TEST PASSED");
    else             $display("BOARD MNIST TEST FAILED (%0d errors)", errors);
    $finish;
  end
  initial begin #300_000_000; $display("TIMEOUT: LED14 stopped toggling (program stuck?)"); $finish; end
endmodule
