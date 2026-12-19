`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 17:14:20
// Design Name: 
// Module Name: imem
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


// Memory-mapped I/O, base 0x8000_0000, register = a[4:2]
//0x00 LED R/W, 0x04 SW R, 0x08 SEG R/W, 0x0C BTN R, 0x10 CYCLES R
//0x14 UART_RX  R {22'b0, overrun, valid, data}W any value = "taken"
//0x18 UART_TX  R {31'b0, busy} W wd[7:0] = byte to send
module mmio(input  logic clk, reset,
            input  logic we,// MemWriteM & isIO
            input  logic[31:0] a, wd,// ALUResultM, StoreDataM
            output logic[31:0] rd, // read data for the core
            input  logic[15:0] sw,
            input  logic[3:0]  btn,
            output logic[15:0] led, segval,
            input  logic rx,  // UART: from the PC (pin B18)
            output logic tx); // UART: to the PC (pin A18)

// 2-flop synchronisers: switches and buttons are not related to our clock
logic [15:0] sw1, sw2;
logic [3:0]  btn1, btn2;
always_ff @(posedge clk) begin
  sw1  <= sw;  sw2 <= sw1;
  btn1 <= btn; btn2<= btn1;
end

logic [31:0] cycles;
always_ff @(posedge clk, posedge reset)
  if (reset) cycles <= 0;
  else cycles <= cycles + 1;
 // write side: registers that drive the outputs
always_ff @(posedge clk, posedge reset)
  if (reset) begin
    led <= 16'h0; segval <= 16'h0;
  end else if (we) begin
    case (a[4:2])
      3'd0: led <= wd[15:0];
      3'd2: segval<= wd[15:0];
      default: ;// SW, BTN, CYCLES are read-only; UART handled below
    endcase
  end

//UART Reciever 
logic [7:0] rxbyte, rxdata;
logic logicrxdone, rxvalid, rxover;
uart_rx urx(clk, reset, rx, rxbyte, rxdone);

logic rxack;
assign rxack = we & (a[4:2] == 3'd5);
always_ff @(posedge clk, posedge reset)
  if (reset) begin
    rxdata <= 0; rxvalid <= 0; rxover <= 0;
  end else if (rxdone) begin
    rxdata  <= rxbyte;
    rxvalid <= 1'b1;
    if (rxvalid & ~rxack) rxover <= 1'b1;
  end else if (rxack) begin
    rxvalid <= 1'b0;
    rxover  <= 1'b0;
end

//UART transmitter 
logic txbusy;
uart_tx utx(clk, reset, we & (a[4:2] == 3'd6), wd[7:0], tx, txbusy);
// read side: combinational mux, used in the Memory stage
always_comb
  case (a[4:2])
    3'd0: rd = {16'b0, led};
    3'd1: rd = {16'b0, sw2};
    3'd2: rd = {16'b0, segval};
    3'd3: rd = {28'b0, btn2};
    3'd4: rd = cycles;
    3'd5: rd = {22'b0, rxover, rxvalid, rxdata};
    3'd6: rd = {31'b0, txbusy};
    default: rd = 32'b0;
  endcase
endmodule
