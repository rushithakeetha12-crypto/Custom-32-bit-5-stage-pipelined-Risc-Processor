module InstructionMemory(
    input [31:0] addr,
    output [31:0] instruction
);

    reg [31:0] mem [255:0];

    assign instruction = mem[addr[9:2]];

    integer i;
    initial begin
        // Initialize all to NOP
        
        for (i = 0; i < 256; i = i + 1)
            mem[i] = 32'h68000000;

        $readmemh("Programs/Program_1.hex", mem);

        for (i = 0; i < 8; i = i + 1)
        $display("IMEM[%0d] = %h", i, mem[i]);
    end
endmodule  