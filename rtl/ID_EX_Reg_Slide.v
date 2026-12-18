`timescale 1ns/1ps
// ID/EX (slide: "OF-EX" register): pc, branchTarget, B, A, op2, instruction, control.
// Extra (needed for forwarding/hazards): op1Addr/op2Addr = register numbers behind A / op2.
module ID_EX_Reg_Slide(
    input             clk, reset, bubble,
    input      [31:0] pc_in, branchTarget_in, B_in, A_in, op2_in, instruction_in,
    input      [3:0]  op1Addr_in, op2Addr_in,
    input             isSt_in, isRet_in, isImmediate_in, isWb_in, isLd_in, isCall_in,
    input             isBeq_in, isBgt_in, isUBranch_in, isCmp_in,
    input      [4:0]  aluOp_in,
    output reg [31:0] pc_out, branchTarget_out, B_out, A_out, op2_out, instruction_out,
    output reg [3:0]  op1Addr_out, op2Addr_out,
    output reg        isSt_out, isRet_out, isImmediate_out, isWb_out, isLd_out, isCall_out,
    output reg        isBeq_out, isBgt_out, isUBranch_out, isCmp_out,
    output reg [4:0]  aluOp_out
);
    localparam [31:0] NOP = 32'h68000000;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_out <= 32'b0; branchTarget_out <= 32'b0; B_out <= 32'b0; A_out <= 32'b0; op2_out <= 32'b0;
            instruction_out <= NOP; op1Addr_out <= 4'b0; op2Addr_out <= 4'b0;
            isSt_out <= 1'b0; isRet_out <= 1'b0; isImmediate_out <= 1'b0; isWb_out <= 1'b0; isLd_out <= 1'b0;
            isCall_out <= 1'b0; isBeq_out <= 1'b0; isBgt_out <= 1'b0; isUBranch_out <= 1'b0; isCmp_out <= 1'b0;
            aluOp_out <= 5'b0;
        end else if (bubble) begin
            pc_out <= 32'b0; branchTarget_out <= 32'b0; B_out <= 32'b0; A_out <= 32'b0; op2_out <= 32'b0;
            instruction_out <= NOP; op1Addr_out <= 4'b0; op2Addr_out <= 4'b0;
            isSt_out <= 1'b0; isRet_out <= 1'b0; isImmediate_out <= 1'b0; isWb_out <= 1'b0; isLd_out <= 1'b0;
            isCall_out <= 1'b0; isBeq_out <= 1'b0; isBgt_out <= 1'b0; isUBranch_out <= 1'b0; isCmp_out <= 1'b0;
            aluOp_out <= 5'b0;
        end else begin
            pc_out <= pc_in; branchTarget_out <= branchTarget_in; B_out <= B_in; A_out <= A_in; op2_out <= op2_in;
            instruction_out <= instruction_in; op1Addr_out <= op1Addr_in; op2Addr_out <= op2Addr_in;
            isSt_out <= isSt_in; isRet_out <= isRet_in; isImmediate_out <= isImmediate_in; isWb_out <= isWb_in;
            isLd_out <= isLd_in; isCall_out <= isCall_in; isBeq_out <= isBeq_in; isBgt_out <= isBgt_in;
            isUBranch_out <= isUBranch_in; isCmp_out <= isCmp_in; aluOp_out <= aluOp_in;
        end
    end
endmodule
