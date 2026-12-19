`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 15.12.2026 14:33:35
// Design Name: 
// Module Name: uart_tx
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


// UART transmitter, 8N1. A one-cycle pulse on start (while not busy) sends data.
// busy is 1 from the cycle after start until the stop bit has been sent completely.
module uart_tx #(parameter int CLKS_PER_BIT = 217)
               (input  logic clk, reset,
                input  logic start,
                input  logic [7:0] data,
                output logic tx,
                output logic busy);

logic [9:0] frame;// {stop=1, data[7:0], start=0}; bit 0 is on the wire now
logic [7:0] cnt;  // cycles inside the current bit
logic [3:0] left; // bits still to send (10 .. 1), 0 = idle

assign busy = (left != 0);
assign tx = busy ? frame[0] : 1'b1;// idle line = 1

always_ff @(posedge clk, posedge reset)
  if (reset) begin
    frame <= 10'h3FF; cnt <= 0; left <= 0;
  end else if (!busy) begin
    if (start) begin frame <= {1'b1, data, 1'b0}; cnt <= 0; left <= 4'd10; end
  end else if (cnt == CLKS_PER_BIT - 1) begin // end of one bit time
    cnt   <= 0;
    frame <= {1'b1, frame[9:1]};// next bit onto the wire shifting right every 217 cycles 
    left  <= left - 1;
  end else
    cnt <= cnt + 1;
endmodule
