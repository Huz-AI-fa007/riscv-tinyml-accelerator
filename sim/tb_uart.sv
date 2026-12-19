`timescale 1ns / 1ps
// Full-SoC testbench for the UART MNIST demo: the testbench plays the laptop.
// It sends 0xFF + 784 pixels over RsRx at 115200 baud, exactly like draw_digit.py, then decodes the
// 46-byte reply on RsTx and checks it against the PC model (tb_images.mem / tb_expected.mem).
// Needs about 240 ms of simulated time (each image takes 68 ms on the wire): in Vivado use "run all".
module tb_uart();
  logic clk100 = 0, btnC = 0, btnU = 0, btnL = 0, btnR = 0, btnD = 0;
  logic [15:0] sw = 16'h8000, led;
  logic [6:0] seg; logic [3:0] an; logic dp;
  logic RsRx = 1'b1, RsTx;                          // the line idles at 1
  int errors = 0;
  logic [7:0] r [0:45];                             // the 46-byte reply

  soc_top dut(.*);
  always #5 clk100 = ~clk100;                       // 100 MHz board clock

  localparam real TBIT = 217 * 40.0;                // one bit at 115200 baud = 8680 ns (25 MHz / 217)

  logic [7:0]  img [0:3*784-1];
  logic [31:0] exp_ [0:3*11-1];
  initial begin
    $readmemh("tb_images.mem",   img);
    $readmemh("tb_expected.mem", exp_);
  end

  // ---------- the laptop side of the UART ----------
  task automatic pc_send(input logic [7:0] b);       // 8N1, LSB first
    RsRx = 0; #(TBIT);
    for (int i = 0; i < 8; i++) begin RsRx = b[i]; #(TBIT); end
    RsRx = 1; #(TBIT);
  endtask

  task automatic pc_recv(output logic [7:0] b);      // wait for a start bit, sample in the middle of each bit
    @(negedge RsTx); #(TBIT * 1.5);
    for (int i = 0; i < 8; i++) begin b[i] = RsTx; #(TBIT); end
    if (RsTx !== 1'b1) begin $display("FAIL: stop bit from the board is not 1"); errors++; end
  endtask

  task automatic send_image(input int n);
    pc_send(8'hFF);
    for (int k = 0; k < 784; k++) begin
      pc_send(img[n*784 + k]);
      if (k == 400 && led[12] !== 1'b1) begin $display("FAIL: LED12 (receiving) is off in the middle of the image"); errors++; end
    end
  endtask

  task automatic classify(input int n, input bit accel, input int count, output int cyc);
    logic [7:0] b; logic [31:0] o; logic [15:0] want; int bad;
    send_image(n);
    for (int i = 0; i < 46; i++) begin pc_recv(b); r[i] = b; end
    cyc = {r[45], r[44], r[43], r[42]};
    bad = 0;
    if (r[0] !== "R")             begin $display("FAIL image %0d: reply starts with %h, not 'R' (52)", n, r[0]); bad++; end
    if (r[1] !== exp_[n*11+10])   begin $display("FAIL image %0d: board says digit %0d, PC model says %0d", n, r[1], exp_[n*11+10]); bad++; end
    for (int i = 0; i < 10; i++) begin
      o = {r[2+4*i+3], r[2+4*i+2], r[2+4*i+1], r[2+4*i]};
      if (o !== exp_[n*11+i]) begin $display("FAIL image %0d: out[%0d] = %0d, PC model %0d", n, i, $signed(o), $signed(exp_[n*11+i])); bad++; end
    end
    #2000;
    want = {4'((count % 100) / 10), 4'(count % 10), accel ? 4'hA : 4'hC, 4'(exp_[n*11+10])};
    if (dut.segval !== want) begin $display("FAIL image %0d: 7-seg = %h, want %h", n, dut.segval, want); bad++; end
    if (led[9:0] !== (10'b1 << exp_[n*11+10]) || led[12] !== 1'b0 || led[13] !== accel) begin
      $display("FAIL image %0d: LED = %b", n, led); bad++; end
    if (bad == 0)
      $display("ok   image %0d (%s): reply 'R', digit %0d, all 10 outputs = PC model, %0d cycles = %0d us, 7-seg %h",
               n, accel ? "dot4a " : "RV32IM", r[1], cyc, cyc / 25, dut.segval);
    errors += bad;
  endtask

  initial begin
    int c_acc, c_acc2, c_sw; int us;
    #20_000;                                            // reset + MMCM lock
    $display("--- garbage first: an image cut short by 0x80, then one cut short by a new 0xFF ---");
    pc_send(8'hFF); for (int k = 0; k < 5; k++) pc_send(img[k]); pc_send(8'h80);    // aborted
    pc_send(8'hFF); for (int k = 0; k < 50; k++) pc_send(img[k]);                    // restarted by the next 0xFF
    $display("--- accelerator mode (SW15 = 1) ---");
    classify(0, 1, 1, c_acc);                           // MNIST "8"
    classify(1, 1, 2, c_acc2);                          // a "4" drawn through draw_digit.py
    btnU = 1; #5000;
    us = dut.segval[15:12]*1000 + dut.segval[11:8]*100 + dut.segval[7:4]*10 + dut.segval[3:0];
    if (us != c_acc2 / 25) begin $display("FAIL btnU: 7-seg shows %h, want %0d us", dut.segval, c_acc2 / 25); errors++; end
    else $display("ok   btnU held: 7-seg = %h = %0d us", dut.segval, us);
    btnU = 0;
    $display("--- plain RV32IM mode (SW15 = 0) ---");
    sw = 16'h0000; #1000;
    classify(2, 0, 3, c_sw);                            // MNIST "3"
    if (c_acc < 25000 || c_acc > 30000) begin $display("FAIL: dot4a took %0d cycles, expected about 27 600", c_acc); errors++; end
    if (c_sw <= 3 * c_acc)              begin $display("FAIL: RV32IM (%0d cycles) is not > 3x slower", c_sw); errors++; end
    $display("speed-up: %0d / %0d cycles = %0d.%0d x", c_sw, c_acc, c_sw / c_acc, (c_sw * 10 / c_acc) % 10);
    if (errors == 0) $display("UART MNIST TEST PASSED");
    else             $display("UART MNIST TEST FAILED (%0d errors)", errors);
    $finish;
  end
  initial begin #400_000_000; $display("TIMEOUT: no reply from the board (program stuck?)"); $finish; end
endmodule

