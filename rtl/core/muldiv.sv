`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05.12.2026 15:30:17
// Design Name: 
// Module Name: muldiv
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


//multiply 
module muldiv(input logic clk, reset,
              input logic MulDivE,
              input logic[2:0]funct3E,
              input logic [31:0]a, b,
              output logic[31:0]result,
              output logic  busy);
              
//multiplication 
logic signed [32:0] ax, bx; // 33-bit signed operands
logic signed [65:0] prod;  // 66-bit signed product
// extra bit 32: copy of bit 31 (signed) or 0 (unsigned)
assign ax = {(funct3E != 3'b011) & a[31], a}; // rs1: unsigned only for mulhu
assign bx = {(funct3E[1] == 1'b0) & b[31], b}; // rs2: unsigned for mulhsu and mulhu
assign prod = ax * bx;  // both operands are SIGNED variables


//division 
typedef enum logic[1:0]{IDLE,BUSY,DONE}st_t; //making a fsm for division 
st_t st;
logic[4:0]cnt;
logic[31:0]R,Q,D;//remainder ,dividend,divisor 
logic negQ,negR;//for negative divisions 
logic isDiv;
logic[32:0]diff;//bit 32 for borrow to check if smaller larger or equal at at subsequenct subs

assign isDiv=MulDivE & funct3E[2];//muldivE check the opcode and the 3rd bit is the division bit 
assign diff={R,Q[31]}-{1'b0,D};//we do the one bit more to the divisor cause our trail is also one bit more and then the overflow issue is not there then 

logic sgn,nA,nB;
assign sgn = ~funct3E[0] ;// for the signed quotient and remainder doing signed division
assign nA=sgn&a[31];
assign nB=sgn&b[31];

always_ff @(posedge clk,posedge reset)
    if(reset)st<=IDLE;
    else case (st)
    IDLE: if(isDiv)begin
        Q<=nA?-a:a;
        D<=nB?-b:b;
        R<=0;
        negQ<=(nA^nB)&(b !=0);
        negR<=nA;
        st<=BUSY;
        cnt<=0;
        end
    BUSY: begin 
        if(diff[32])begin
        R<={R[30:0],Q[31]};
        Q<={Q[30:0],1'b0};
        end else begin 
            R<=diff[31:0];
            Q<={Q[30:0],1'b1};
        end 
        cnt<=cnt+1;
        if(cnt==31) st<=DONE;
    end 
    DONE: st<=IDLE;
    default :st<=IDLE;
   endcase
        

assign busy=isDiv&(st !=DONE);//till then pipeline waits 
logic [31:0] divres;
assign divres = funct3E[1] ? (negR ? -R : R)     // rem, remu
                             : (negQ ? -Q : Q);    // div, divu
assign result = funct3E[2] ? divres
                             : (funct3E == 3'b000 ? prod[31:0] : prod[63:32]);


endmodule
