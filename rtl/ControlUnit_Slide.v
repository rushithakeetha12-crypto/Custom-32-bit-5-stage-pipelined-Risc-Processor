`timescale 1ns/1ps
// Control unit of the slide ("Five Stage Pipeline SimpleRISC Processor: Microarchitecture").
// Produces exactly the control signals drawn on the slide: isSt, isRet, isImmediate, isWb, isLd,
// isCall, isBeq, isBgt, isUBranch (+ aluSignals as 'aluOp'), plus isCmp (flags write) and two
// hazard-information outputs (usesOp1/usesOp2) used only by the hazard detection unit.
// Opcodes (slide): add 00000 sub 00001 mul 00010 div 00011 mod 00100 cmp 00101 and 00110 or 00111
//                  not 01000 mov 01001 lsl 01010 lsr 01011 asr 01100 nop 01101 ld 01110 st 01111
//                  beq 10000 bgt 10001 b 10010 call 10011 ret 10100      (others: treated as nop)
module ControlUnit_Slide(
    input  [31:0] instruction,
    output        isSt, isRet, isImmediate, isWb, isLd, isCall,
    output        isBeq, isBgt, isUBranch, isCmp,
    output [4:0]  aluOp,
    output        usesOp1, usesOp2
);
    wire [4:0] op = instruction[31:27];
    wire       I  = instruction[26];

    wire aluGrp = (op <= 5'd12);                 // add sub mul div mod cmp and or not mov lsl lsr asr
    assign isLd      = (op == 5'b01110);
    assign isSt      = (op == 5'b01111);
    assign isBeq     = (op == 5'b10000);
    assign isBgt     = (op == 5'b10001);
    assign isCall    = (op == 5'b10011);
    assign isRet     = (op == 5'b10100);
    assign isUBranch = (op == 5'b10010) | isCall | isRet;     // b, call, ret
    assign isCmp     = (op == 5'b00101);
    assign isWb      = (aluGrp & ~isCmp) | isLd | isCall;     // call writes ra(15)
    assign isImmediate = aluGrp ? I : (isLd | isSt);          // ld/st always use imm
    assign aluOp     = aluGrp ? op : 5'b00000;                // ld/st/others: add (address)

    // which register operands the instruction really reads
    assign usesOp1 = (aluGrp & (op != 5'b01000) & (op != 5'b01001)) | isLd | isSt | isRet; // not/mov ignore rs1
    assign usesOp2 = (aluGrp & ~I) | isSt;                                                  // rs2, or rd for st
endmodule
