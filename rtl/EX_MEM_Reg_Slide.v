`timescale 1ns/1ps
// EX/MEM (slide: "EX-MA" register): pc, aluResult, op2, instruction, control.
module EX_MEM_Reg_Slide(
    input             clk, reset,
    input      [31:0] pc_in, aluResult_in, op2_in, instruction_in,
    input             isLd_in, isSt_in, isWb_in, isCall_in,
    output reg [31:0] pc_out, aluResult_out, op2_out, instruction_out,
    output reg        isLd_out, isSt_out, isWb_out, isCall_out
);
    localparam [31:0] NOP = 32'h68000000;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_out <= 32'b0; aluResult_out <= 32'b0; op2_out <= 32'b0; instruction_out <= NOP;
            isLd_out <= 1'b0; isSt_out <= 1'b0; isWb_out <= 1'b0; isCall_out <= 1'b0;
        end else begin
            pc_out <= pc_in; aluResult_out <= aluResult_in; op2_out <= op2_in; instruction_out <= instruction_in;
            isLd_out <= isLd_in; isSt_out <= isSt_in; isWb_out <= isWb_in; isCall_out <= isCall_in;
        end
    end
endmodule
