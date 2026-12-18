`timescale 1ns/1ps
// 16 x 32 register file (r14 = sp, r15 = ra) : 2 read ports (op1, op2), 1 write port.
// Write-through bypass: a value being written in WB this cycle is visible on the read ports.
module RegisterFile_Slide(
    input         clk,
    input         wrEn,
    input  [3:0]  wrAddr,
    input  [31:0] wrData,
    input  [3:0]  rdAddr1, rdAddr2,
    output [31:0] op1, op2,
    input  [3:0]  dbgAddr,       // debug read port (board display); unused by the CPU
    output [31:0] dbgData
);
    reg [31:0] regs [0:15];
    integer i;
    initial for (i = 0; i < 16; i = i + 1) regs[i] = 32'b0;
    assign op1 = (wrEn && (wrAddr == rdAddr1)) ? wrData : regs[rdAddr1];
    assign op2 = (wrEn && (wrAddr == rdAddr2)) ? wrData : regs[rdAddr2];
    assign dbgData = regs[dbgAddr];
    always @(posedge clk) if (wrEn) regs[wrAddr] <= wrData;
endmodule
