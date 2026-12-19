`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.12.2026 16:01:29
// Design Name: 
// Module Name: extend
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


module extend(
    input logic [31:7]instr,
    input logic [2:0] immsrc,
    output logic [31:0]immext
    );
    
always_comb
    case(immsrc)
        // I type 
        3'b000: immext={{20{instr[31]}},instr[31:20]};
        // s type store
        3'b001:immext={{20{instr[31]}},instr[31:25],instr[11:7]};
        // b type 
        3'b010: immext={{20{instr[31]}},instr[7],instr[30:25],instr[11:8],1'b0};
        //j type (jal)
       3'b011: immext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
       //u type lui and auipc
       3'b100: immext = {instr[31:12], 12'b0};   
        
        default:immext=32'bx;
        
     endcase 
        
        
endmodule
