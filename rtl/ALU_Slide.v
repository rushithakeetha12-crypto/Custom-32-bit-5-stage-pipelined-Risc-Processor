`timescale 1ns/1ps
// ALU of the slide. aluOp = opcode of the ALU group (ld/st use add). Also produces the
// two flag values (E, GT) that cmp stores in the flags register.
module ALU_Slide(
    input      [31:0] A, B,
    input      [4:0]  aluOp,
    output reg [31:0] aluResult,
    output            flagE, flagGT
);
    // Unsigned restoring divider (32 iterations, constant bound) - quotient in [31:0], remainder in [63:32].
    // Written out explicitly so every synthesis tool accepts it (no '/' or '%' on variable operands).
    function [63:0] divmod;
        input [31:0] n, d;
        reg   [32:0] r;
        reg   [31:0] q;
        integer      k;
        begin
            r = 33'b0; q = 32'b0;
            for (k = 31; k >= 0; k = k - 1) begin
                r = {r[31:0], n[k]};
                if (r >= {1'b0, d}) begin r = r - {1'b0, d}; q[k] = 1'b1; end
            end
            divmod = {r[31:0], q};
        end
    endfunction
    wire [63:0] dm = divmod(A, B);

    always @(*) begin
        aluResult = 32'b0;
        case (aluOp)
            5'b00000: aluResult = A + B;                       // add (also ld/st address)
            5'b00001: aluResult = A - B;                       // sub
            5'b00010: aluResult = A * B;                       // mul
            5'b00011: if (B != 32'b0) aluResult = dm[31:0];   // div (unsigned, /0 -> 0)
            5'b00100: if (B != 32'b0) aluResult = dm[63:32];  // mod (unsigned, %0 -> 0)
            5'b00101: aluResult = 32'b0;                       // cmp : only flags
            5'b00110: aluResult = A & B;                       // and
            5'b00111: aluResult = A | B;                       // or
            5'b01000: aluResult = ~B;                          // not  rd = ~op2
            5'b01001: aluResult = B;                           // mov  rd = op2
            5'b01010: aluResult = A << B[4:0];                 // lsl
            5'b01011: aluResult = A >> B[4:0];                 // lsr
            5'b01100: aluResult = $signed(A) >>> B[4:0];       // asr
            default:  aluResult = 32'b0;
        endcase
    end
    assign flagE  = (A == B);
    assign flagGT = ($signed(A) > $signed(B));
endmodule
