`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07.12.2026 15:59:23
// Design Name: 
// Module Name: sevenseg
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


module sevenseg(input logic clk, reset,
                input logic[15:0] val,
                output logic[6:0]  seg,
                output logic [3:0]an,
                output logic dp);
logic [16:0] refresh;
always_ff @(posedge clk, posedge reset)
   if (reset) refresh <= 0; else refresh <= refresh + 1;

logic [1:0] digit;  logic [3:0] nib;
assign digit = refresh[16:15];
always_comb begin
   an = 4'b1111;  an[digit] = 1'b0;// one digit on (active low)
   nib = val[4*digit +: 4];// its 4 bits
end

always_comb
   case (nib)//  gfedcba
     4'h0: seg = ~7'b0111111;  4'h1: seg = ~7'b0000110;
     4'h2: seg = ~7'b1011011;  4'h3: seg = ~7'b1001111;
     4'h4: seg = ~7'b1100110;  4'h5: seg = ~7'b1101101;
     4'h6: seg = ~7'b1111101;  4'h7: seg = ~7'b0000111;
     4'h8: seg = ~7'b1111111;  4'h9: seg = ~7'b1101111;
     4'hA: seg = ~7'b1110111;  4'hB: seg = ~7'b1111100;
     4'hC: seg = ~7'b0111001;  4'hD: seg = ~7'b1011110;
     4'hE: seg = ~7'b1111001;  default: seg = ~7'b1110001;  // F
  endcase
assign dp = 1'b1;// decimal point off
endmodule
