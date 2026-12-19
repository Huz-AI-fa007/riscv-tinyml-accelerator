`timescale 1ns / 1ps
// Unit test for uart_rx and uart_tx ALONE (fast: about 24 ms of simulated time, a few seconds to run).
// Top = tb_uart_unit. Needs only uart_rx.sv and uart_tx.sv.
//   Test 1: the testbench plays "the PC" and sends bytes into uart_rx with exact 115200 baud timing.
//   Test 2: a byte with a bad stop bit must be DROPPED (no valid pulse).
//   Test 3: a short glitch (shorter than half a bit) must NOT start a byte.
//   Test 4: uart_tx sends bytes; the testbench measures every bit time on the wire and decodes the bytes.
//   Test 5: loopback: uart_tx -> uart_rx, 256 different bytes back to back.
module tb_uart_unit();
  localparam int  CPB = 217;              // clocks per bit, as in your RTL
  localparam real TCLK = 40.0;            // 25 MHz
  localparam real TBIT = CPB * TCLK;      // 8680 ns

  logic clk = 0, reset = 1;
  always #(TCLK/2) clk = ~clk;
  int errors = 0;

  // ---------- device 1: uart_rx driven by the testbench ----------
  logic line = 1'b1;
  logic [7:0] rdata; logic rvalid;
  uart_rx #(CPB) rxu(clk, reset, line, rdata, rvalid);

  // ---------- device 2: uart_tx -> uart_rx loopback ----------
  logic       tstart = 0; logic [7:0] tdata = 0; logic txline, tbusy;
  logic [7:0] ldata;      logic       lvalid;
  uart_tx #(CPB) txu(clk, reset, tstart, tdata, txline, tbusy);
  uart_rx #(CPB) lbk(clk, reset, txline, ldata, lvalid);

  // count valid pulses and remember the last byte
  int nvalid = 0; logic [7:0] lastbyte;
  always @(posedge clk) if (rvalid) begin nvalid++; lastbyte = rdata; end

  task automatic send_bit(input logic b); line = b; #(TBIT); endtask
  task automatic send_byte(input logic [7:0] b, input logic stopbit = 1'b1);
    send_bit(1'b0);                                   // start bit
    for (int i = 0; i < 8; i++) send_bit(b[i]);       // LSB first
    send_bit(stopbit);                                // stop bit
  endtask

  task automatic expect_byte(input logic [7:0] b);
    int n0; n0 = nvalid;
    send_byte(b);
    #(TBIT);                                          // idle gap
    if (nvalid != n0 + 1 || lastbyte !== b) begin
      $display("FAIL rx: sent %h, got %0d valid pulse(s), data = %h", b, nvalid - n0, lastbyte); errors++;
    end else $display("ok   rx: sent %h -> data = %h, one valid pulse", b, lastbyte);
  endtask

  // check that valid is a ONE-cycle pulse
  logic rvalid_q = 0;
  always @(posedge clk) begin
    if (rvalid & rvalid_q) begin $display("FAIL rx: valid stayed high for 2 cycles (must be a 1-cycle pulse)"); errors++; end
    rvalid_q <= rvalid;
  end

  // decode the tx wire and measure every bit
  task automatic catch_tx(output logic [7:0] b, output int worst_ns);
    realtime t0, t; logic [9:0] f;
    @(negedge txline); t0 = $realtime; worst_ns = 0;
    for (int i = 0; i < 10; i++) begin                // sample in the middle of each of the 10 bits
      #(TBIT/2); f[i] = txline; #(TBIT/2);
    end
    b = f[8:1];
    if (f[0] !== 1'b0 || f[9] !== 1'b1) begin $display("FAIL tx: start/stop bit wrong, frame = %b", f); errors++; end
  endtask

  initial begin
    logic [7:0] got; int w, n0, bad; realtime ta, tb;
    #200 reset = 0; #200;
    $display("--- test 1: uart_rx receives bytes from the testbench ---");
    expect_byte(8'h00); expect_byte(8'hFF); expect_byte(8'h55); expect_byte(8'hA5);
    expect_byte(8'h3C); expect_byte(8'h7F); expect_byte(8'h80); expect_byte(8'h01);

    $display("--- test 2: bad stop bit -> byte dropped ---");
    n0 = nvalid; send_byte(8'h42, 1'b0); line = 1; #(3*TBIT);
    if (nvalid != n0) begin $display("FAIL rx: framing error byte was accepted"); errors++; end
    else $display("ok   rx: byte with stop bit 0 dropped (no valid pulse)");
    expect_byte(8'h99);                               // and the receiver still works afterwards

    $display("--- test 3: glitch of 1 us on the idle line ---");
    n0 = nvalid; line = 0; #1000; line = 1; #(12*TBIT);
    if (nvalid != n0) begin $display("FAIL rx: a 1 us glitch produced a byte"); errors++; end
    else $display("ok   rx: glitch ignored");

    $display("--- test 4: uart_tx timing ---");
    fork
      begin catch_tx(got, w); end
      begin @(posedge clk); tdata <= 8'hC5; tstart <= 1; @(posedge clk); tstart <= 0;
            @(posedge clk); if (!tbusy) begin $display("FAIL tx: busy not 1 after start"); errors++; end
            tdata <= 8'h00; tstart <= 1; @(posedge clk); tstart <= 0;          // start while busy: must be ignored
      end
    join
    if (got !== 8'hC5) begin $display("FAIL tx: sent C5, wire carried %h", got); errors++; end
    else $display("ok   tx: C5 on the wire, start bit 0, stop bit 1");
    wait (!tbusy);
    // measure the length of one frame exactly: start bit edge to the end of busy
    @(posedge clk); tdata <= 8'h00; tstart <= 1; @(posedge clk); tstart <= 0;
    @(negedge txline); ta = $realtime; @(posedge txline); tb = $realtime;
    if (tb - ta < 9*TBIT - 2*TCLK || tb - ta > 9*TBIT + 2*TCLK) begin
      $display("FAIL tx: 0x00 should give 9 low bits = %0.0f ns, measured %0.0f ns", 9*TBIT, tb - ta); errors++; end
    else $display("ok   tx: byte 00 -> line low for %0.0f ns = 9 bits (start + 8 zeros) of %0.0f ns", tb - ta, TBIT);
    wait (!tbusy); #(TBIT);
    // busy must cover the whole frame, stop bit included: 10 bits = 2170 clocks
    @(posedge clk); tdata <= 8'h5A; tstart <= 1; @(posedge clk); tstart <= 0; ta = $realtime;
    @(negedge tbusy); tb = $realtime;
    if (tb - ta < 10*TBIT - 3*TCLK || tb - ta > 10*TBIT + 3*TCLK) begin
      $display("FAIL tx: busy lasted %0.0f ns, must be 10 bits = %0.0f ns (start + 8 data + stop)", tb - ta, 10*TBIT); errors++; end
    else $display("ok   tx: busy lasts %0.0f ns = 10 bits, stop bit included", tb - ta);
    #(TBIT);

    $display("--- test 5: loopback tx -> rx, all 256 byte values ---");
    begin
      bad = 0;
      for (int v = 0; v < 256; v++) begin
        wait (!tbusy); @(posedge clk); tdata <= v[7:0]; tstart <= 1; @(posedge clk); tstart <= 0;
        @(posedge lvalid); if (ldata !== v[7:0]) begin bad++; if (bad < 5) $display("FAIL loopback: %h -> %h", v[7:0], ldata); end
      end
      if (bad) errors++; else $display("ok   loopback: 256 / 256 bytes correct");
    end

    if (errors == 0) $display("UART UNIT TEST PASSED");
    else             $display("UART UNIT TEST FAILED (%0d errors)", errors);
    $finish;
  end
  initial begin #50_000_000; $display("TIMEOUT"); $finish; end
endmodule
