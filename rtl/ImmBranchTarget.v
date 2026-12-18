`timescale 1ns/1ps
// "Immediate and branch target" block of the slide.
//   immx         = sign-extend(instruction[17:0])                    (immediate format, imm = bits 1-18)
//   branchTarget = pc + sign-extend(instruction[26:0]) << SHIFT       (branch format, offset = bits 1-27)
// SHIFT = 2: offset counts words (standard SimpleRISC). Set 0 for a byte offset. (ASSUMPTION, see docs)
module ImmBranchTarget #(parameter SHIFT = 2)(
    input  [31:0] pc,
    input  [31:0] instruction,
    output [31:0] immx,
    output [31:0] branchTarget
);
    wire [31:0] off27 = {{5{instruction[26]}}, instruction[26:0]};
    assign immx         = {{14{instruction[17]}}, instruction[17:0]};
    assign branchTarget = pc + (off27 << SHIFT);
endmodule
