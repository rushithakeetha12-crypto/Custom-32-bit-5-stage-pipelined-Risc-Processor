`timescale 1ns/1ps
// Load-use stall + branch flush control.
//  load-use : instruction in EX is a load (isLd) whose rd is really read by the instruction in ID
//             -> hold PC and IF/ID one cycle, bubble into ID/EX.
//  isBranchTaken (from EX; b, beq, bgt, call, ret) -> PC <- branchPC, flush IF/ID and ID/EX.
module HazardDetectionUnit_Slide(
    input        idex_isLd,
    input  [3:0] idex_rd,
    input  [3:0] id_op1Addr, id_op2Addr,
    input        id_usesOp1, id_usesOp2,
    input        isBranchTaken,
    output       stall, pc_en, ifid_en, ifid_flush, idex_bubble
);
    wire loadUse = idex_isLd &&
                   ((id_usesOp1 && (idex_rd == id_op1Addr)) ||
                    (id_usesOp2 && (idex_rd == id_op2Addr)));
    assign stall       = loadUse && !isBranchTaken;
    assign pc_en       = isBranchTaken || !stall;
    assign ifid_en     = !stall;
    assign ifid_flush  = isBranchTaken;
    assign idex_bubble = isBranchTaken || stall;
endmodule
