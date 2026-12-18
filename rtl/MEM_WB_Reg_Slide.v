`timescale 1ns/1ps
// MEM/WB (slide: "MA-RW" register): pc, ldResult, aluResult, instruction, control.
module MEM_WB_Reg_Slide(
    input             clk, reset,
    input      [31:0] pc_in, ldResult_in, aluResult_in, instruction_in,
    input             isLd_in, isWb_in, isCall_in,
    output reg [31:0] pc_out, ldResult_out, aluResult_out, instruction_out,
    output reg        isLd_out, isWb_out, isCall_out
);
    localparam [31:0] NOP = 32'h68000000;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_out <= 32'b0; ldResult_out <= 32'b0; aluResult_out <= 32'b0; instruction_out <= NOP;
            isLd_out <= 1'b0; isWb_out <= 1'b0; isCall_out <= 1'b0;
        end else begin
            pc_out <= pc_in; ldResult_out <= ldResult_in; aluResult_out <= aluResult_in; instruction_out <= instruction_in;
            isLd_out <= isLd_in; isWb_out <= isWb_in; isCall_out <= isCall_in;
        end
    end
endmodule
