`timescale 1ns/1ps
// Branch unit of the slide: inputs isBeq / isBgt / isUBranch and the flags.
module BranchUnit_Slide(
    input  isBeq, isBgt, isUBranch, flagE, flagGT,
    output isBranchTaken
);
    assign isBranchTaken = isUBranch | (isBeq & flagE) | (isBgt & flagGT);
endmodule
