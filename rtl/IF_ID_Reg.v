`timescale 1ns/1ps
// IF/ID (slide: "IF-OF" register): pc, instruction. NOP = 0x68000000 (opcode 01101).
module IF_ID_Reg(
    input             clk, reset, en, flush,
    input      [31:0] pc_in, instruction_in,
    output reg [31:0] pc_out, instruction_out
);
    localparam [31:0] NOP = 32'h68000000;
    always @(posedge clk or posedge reset) begin
        if (reset)      begin pc_out <= 32'b0; instruction_out <= NOP; end
        else if (flush) begin pc_out <= 32'b0; instruction_out <= NOP; end
        else if (en)    begin pc_out <= pc_in; instruction_out <= instruction_in; end
    end
endmodule
