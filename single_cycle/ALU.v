module ALU(
    input [31:0] a, b, // First Operand Second Operand
    input [4:0] aluOp,  // FIVE Bit Opcode to do Operations
    output reg [31:0] result, // 32 Bit Result
    output zero, // Branch Decision
    output greater
);

    always @(*) begin
        case(aluOp)
            // Arithmetic
            5'b00000: result = a + b;
            5'b00001: result = a - b;
            5'b00010: result = a * b;
            5'b00011: begin
                if(b != 0) 
                result = a / b; 
            end
            5'b00100: result = a % b;

            // Comparison (SIGNED)
            5'b00101: result = ($signed(a) < $signed(b)) ? 32'b1 : 32'b0;
            
            // Logical
            5'b00110: result = a & b;
            5'b00111: result = a | b;
            5'b01000: result = ~a;

            // Move
            5'b01001: result = b;

            // Shifts
            5'b01010: result = a << (b & 5'h1F);
            5'b01011: result = a >> (b & 5'h1F); // or >>> for arithmetic
            5'b01100: result = $signed(a) >>> (b & 5'h1F);
            
            default: result = 32'b0;
        endcase
    end

    assign zero = (result == 32'b0);
    assign greater = ($signed(a) > $signed(b));

endmodule  