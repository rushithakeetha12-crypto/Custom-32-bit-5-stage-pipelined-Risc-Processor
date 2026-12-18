module ControlUnit(
    input [31:0] instruction, // 32 bit Instruction
    
    output reg regWrite,   // write to register
    output reg aluSrc,     // choose immediate or register
    output reg memRead,    // read from memory
    output reg memWrite,   // write to memory
    output reg memToReg,   // select memory output
    output reg branch_eq,     // branch equal instruction
    output reg branch_gt,   // brannch greater instruction
    output reg jump,       // jump instruction
    output reg [4:0] aluOp // ALU operation
);

    // Extract fields
    wire [4:0] op;
    wire I;

    assign op = instruction[31:27]; // opcode
    assign I  = instruction[26];    // immediate bit

    always @(*) begin
        // DEFAULT VALUES (IMPORTANT)
        regWrite = 0;
        aluSrc   = 0;
        memRead  = 0;
        memWrite = 0;
        memToReg = 0;
        branch_eq   = 0;
        branch_gt   = 0;
        jump     = 0;
        aluOp    = 5'b00000;

        // OPCODE DECODING
        case(op)

            // =========================
            // 🔵 ALU REGISTER FORMAT (I = 0)
            // =========================
            5'b00000: begin // ADD
                    regWrite = 1; // write result
                    aluSrc   = I; // register operation b - register
                    aluOp    = 5'b00000;                    
            end

            5'b00001: begin // SUB
                    regWrite = 1; // write result
                    aluSrc   = I; 
                    aluOp    = 5'b00001;                    
            end

            5'b00010: begin // MUL
                    regWrite = 1; // write result
                    aluSrc   = I; 
                    aluOp    = 5'b00010;                    
            end

            5'b00011: begin // DIV
                    regWrite = 1; // write result
                    aluSrc   = I; 
                    aluOp    = 5'b00011;                    
            end

            5'b00100: begin // MOD
                    regWrite = 1; // write result
                    aluSrc   = I; // register operation b - register
                    aluOp    = 5'b00100;                    
            end
 
            5'b01001: begin // MOV
                regWrite = 1;
                aluSrc   = 1;   
                aluOp    = 5'b01001;
            end

            // lOGICAL INSTRUCTIONS  
            5'b00110: begin // AND
                regWrite = 1;
                aluSrc   = I;
                aluOp    = 5'b00110;
            end

            5'b00111: begin // OR
                regWrite = 1;
                aluSrc   = I;
                aluOp    = 5'b00111;
            end

            5'b01000: begin // NOT
                regWrite = 1;
                aluSrc = I;
                aluOp    = 5'b01000;
            end

            // SHIFT OPERATIONS
            5'b01010: begin // LSL
                regWrite = 1;
                aluSrc   = I;
                aluOp    = 5'b01010;
            end

            5'b01011: begin // LSR
                regWrite = 1;
                aluSrc   = I;
                aluOp    = 5'b01011;
            end

            5'b01100: begin // ASR
                regWrite = 1;
                aluSrc   = I;
                aluOp    = 5'b01100;
            end
            // Load Store Instructions
            5'b01110: begin // LOAD
                regWrite = 1;
                aluSrc   = 1;
                memRead  = 1;
                memToReg = 1;
                aluOp    = 5'b00000; 
            end

            5'b01111: begin // STORE
                aluSrc   = 1;
                memWrite = 1;
                aluOp    = 5'b00000;
            end
          
            // Branch Instructions 
            5'b10000: begin // BEQ
                branch_eq = 1;
                aluOp  = 5'b00001; // subtraction for compare
            end

            5'b10001: begin // BGT
                branch_gt = 1;
                aluOp  = 5'b00001; // subtraction for compare
            end

            5'b10010: begin // B
                jump = 1;
            end
            // NOP
            5'b01101: begin
                // do nothing
            end

        endcase
    end
 
endmodule