`timescale 1ns/1ps
module DataMemory(
    input clk,
    input memRead, memWrite,
    input [31:0] addr,
    input [31:0] writeData,
    output [31:0] readData
);

    reg [31:0] mem [255:0]; 
    wire [7:0] index; 
    assign index = addr[9:2]; // aligned access 
    
    // READ 
    assign readData = (memRead) ? mem[index] : 32'b0;

    // Initialize memory
    integer i;
    initial begin
        for (i = 0; i < 256; i = i + 1)
            mem[i] = 32'b0;
    end

    always @(posedge clk) begin
        if (memWrite) begin
            mem[index] <= writeData;
            $display("WRITE @%0t: MEM[%0d] = %0d",$time, index, writeData);
        end
    end

endmodule