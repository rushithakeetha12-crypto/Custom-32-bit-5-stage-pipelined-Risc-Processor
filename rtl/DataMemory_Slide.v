`timescale 1ns/1ps
// Data memory: 256 words, word index = addr[9:2], synchronous write, combinational read gated by memRead.
// Same behaviour as single_cycle/Data_Memory.v (without the $display), so the project needs no file from single_cycle/.
module DataMemory_Slide(
    input         clk,
    input         memRead, memWrite,
    input  [31:0] addr,
    input  [31:0] writeData,
    output [31:0] readData
);
    reg [31:0] mem [0:255];
    wire [7:0] index = addr[9:2];
    assign readData = memRead ? mem[index] : 32'b0;
    integer i;
    initial for (i = 0; i < 256; i = i + 1) mem[i] = 32'b0;
    always @(posedge clk) if (memWrite) mem[index] <= writeData;
endmodule
