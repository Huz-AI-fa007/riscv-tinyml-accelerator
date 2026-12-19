`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 15.12.2026 13:10:14
// Design Name: 
// Module Name: uart_rx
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


// UART receiver, 8N1 (1 start bit, 8 data bits LSB first, no parity, 1 stop bit).
// CLKS_PER_BIT = clock frequency / baud rate = 25 000 000 / 115 200 = 217 (0.006 % error). cause it is coming 115207 
// valid is a ONE-cycle pulse when a byte with a good stop bit has arrived; data holds it until the next byte.
module uart_rx #(parameter int CLKS_PER_BIT = 217)
               (input  logic clk, reset,
                input  logic rx,//(not synchronised yet)
                output logic [7:0]data,
                output logic valid);

 //2 flop synchroniser 
logic rx1, rxs;
always_ff @(posedge clk, posedge reset)
  if (reset) begin rx1 <= 1'b1;rxs <= 1'b1; end
  else       begin rx1 <= rx;rxs <= rx1;  end

typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
state_t state;
logic [7:0] cnt; // counts clock cycles inside one bit (0 .. 216)
logic [2:0] bitn; // which data bit we are on (0 .. 7)
logic[7:0] shreg;


//also keep in mind rsx is active low 
always_ff @(posedge clk, posedge reset)
  if (reset) begin
    state <= IDLE;cnt <= 0; bitn <= 0; shreg <= 0; data <= 0; valid <= 0;
  end else begin
    valid <= 1'b0;// default: no new byte this cycle
    case (state)
      IDLE:  if (~rxs) begin state <= START; cnt <= 0; end // falling edge = start bit begins
      START: if (cnt == CLKS_PER_BIT/2 - 1) begin                 // middle of the start bit
              if (~rxs) begin state <= DATA; cnt <= 0; bitn <= 0; end
               else state <= IDLE; // it was only a glitch
             end else cnt <= cnt + 1;
      DATA:  if (cnt == CLKS_PER_BIT - 1) begin // middle of a data bit
               cnt   <= 0;
               shreg <= {rxs, shreg[7:1]};// LSB arrives first: shift in from the left
               if (bitn == 3'd7) state <= STOP;
             else bitn  <= bitn + 1;
            end else cnt <= cnt + 1;
     STOP:  if (cnt == CLKS_PER_BIT - 1) begin// middle of the stop bit
               state <= IDLE;
               if (rxs) begin data <= shreg; valid <= 1'b1; end   // stop bit 0 = framing error: drop the byte
             end else cnt <= cnt + 1;
    endcase
   end
endmodule