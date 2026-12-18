`timescale 1ns/1ps
// Forwarding for the two register operands that reach EX (op1 -> A, op2 -> B / store data).
//  00 : value from ID/EX (register file read in ID)
//  01 : EX/MEM result (instruction now in MEM)  - aluResult, or pc+4 for call
//  10 : MEM/WB result (instruction now in WB)   - 'data' of the write-back mux
// Destination register of a writer = isCall ? 15 : rd (same mux as the slide's WB stage).
module ForwardingUnit_Slide(
    input  [3:0] idex_op1Addr, idex_op2Addr,
    input        exmem_isWb, memwb_isWb,
    input  [3:0] exmem_dest, memwb_dest,
    output [1:0] fwd1, fwd2
);
    wire ex1 = exmem_isWb && (exmem_dest == idex_op1Addr);
    wire ex2 = exmem_isWb && (exmem_dest == idex_op2Addr);
    wire wb1 = memwb_isWb && (memwb_dest == idex_op1Addr);
    wire wb2 = memwb_isWb && (memwb_dest == idex_op2Addr);
    assign fwd1 = ex1 ? 2'b01 : (wb1 ? 2'b10 : 2'b00);
    assign fwd2 = ex2 ? 2'b01 : (wb2 ? 2'b10 : 2'b00);
endmodule
