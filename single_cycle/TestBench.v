`timescale 1ns/1ps

module tb_SingleCycleCPU;

    reg clk;
    reg reset;

    // Instantiate CPU
    SingleCycleCPU uut (
        .clk(clk),
        .reset(reset)
    );

   
    // CLOCK GENERATION

    always #5 clk = ~clk;  // 10ns clock period

    // INITIAL BLOCK
    initial begin
        clk = 0;
        reset = 1;

        // Apply reset
        #10;
        reset = 0;

        // Run simulation
        #200;

        $finish;
    end
    // MONITOR OUTPUT

integer i;

initial begin
    #200;  // wait until program finishes

    $display("\n==== FINAL REGISTER DUMP ====");
    for (i = 0; i < 16; i = i + 1) begin
        $display("R%0d = %0d", i, uut.regfile.regs[i]);
    end
end

    initial begin
        $dumpfile("output.vcd");
        $dumpvars(0,tb_SingleCycleCPU);
    end
 
endmodule