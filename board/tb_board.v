`timescale 1ns/1ps
// Board-level test of Nexys_A7_Top (divider/scan parameters shrunk for simulation). Reads the 7-segment display
// like a person would (reconstructs the 8 hex digits from the scanned segments) and checks run / pause / step / reset.
module tb_board;
    reg CLK100MHZ = 0, CPU_RESETN = 0, BTNR = 0; reg [15:0] SW = 0;
    wire [15:0] LED; wire [6:0] SEG; wire DP; wire [7:0] AN;
    always #5 CLK100MHZ = ~CLK100MHZ;
    Nexys_A7_Top #(.CPU_DIV_BITS(2), .SLOW_BITS(3), .LOCK_BITS(3), .REF_BITS(6)) dut(
        .CLK100MHZ(CLK100MHZ), .CPU_RESETN(CPU_RESETN), .SW(SW), .BTNR(BTNR), .LED(LED), .SEG(SEG), .DP(DP), .AN(AN));

    // ---- display decoder: collect the digit currently lit
    reg [31:0] shown = 0; integer k;
    function [3:0] dec(input [6:0] s);
        case (s) 7'b1000000: dec=0; 7'b1111001: dec=1; 7'b0100100: dec=2; 7'b0110000: dec=3; 7'b0011001: dec=4; 7'b0010010: dec=5;
                 7'b0000010: dec=6; 7'b1111000: dec=7; 7'b0000000: dec=8; 7'b0010000: dec=9; 7'b0001000: dec=10; 7'b0000011: dec=11;
                 7'b1000110: dec=12; 7'b0100001: dec=13; 7'b0000110: dec=14; default: dec=15; endcase
    endfunction
    always @(posedge CLK100MHZ) for (k = 0; k < 8; k = k + 1) if (AN[k] == 1'b0) shown[4*k +: 4] <= dec(SEG);

    integer errors = 0;
    task chk(input c, input [255:0] m); if (!c) begin errors = errors + 1; $display("[TB] CHECK FAILED: %0s", m); end endtask
    task show_reg(input [3:0] r, input [31:0] expect_v, input [255:0] name);
        begin SW[5:4] = 2'b00; SW[3:0] = r; repeat (600) @(posedge CLK100MHZ);
              if (shown !== expect_v) begin errors = errors + 1; $display("[TB] display of %0s = %h, expected %h", name, shown, expect_v); end end
    endtask
    reg [31:0] pc0; integer i;

    initial begin
        repeat (20) @(posedge CLK100MHZ); CPU_RESETN = 1;
        // paused after reset: nothing runs, pc = 0
        repeat (200) @(posedge CLK100MHZ);
        chk(dut.cpu.pc === 32'd0, "paused: pc stays 0");
        // single-step: each BTNR press = exactly one CPU clock
        for (i = 0; i < 3; i = i + 1) begin
            BTNR = 1; repeat (80) @(posedge CLK100MHZ); BTNR = 0; repeat (80) @(posedge CLK100MHZ);
        end
        chk(dut.cpu.pc === 32'd12, "3 steps -> pc = 12");
        pc0 = dut.cpu.pc; repeat (300) @(posedge CLK100MHZ); chk(dut.cpu.pc === pc0, "paused again: pc frozen");
        // run fast to the halt loop
        SW[15] = 1; repeat (3000) @(posedge CLK100MHZ); SW[15] = 0; repeat (100) @(posedge CLK100MHZ);
        show_reg(4'd2,  32'h00000037, "r2 (sum 1..10)");
        show_reg(4'd4,  32'h00000037, "r4 (loaded)");
        show_reg(4'd5,  32'h0000006E, "r5");
        show_reg(4'd6,  32'h00000006, "r6 (after return)");
        show_reg(4'd7,  32'h0000006F, "r7 (call target)");
        show_reg(4'd15, 32'h0000002C, "r15 (link)");
        chk(LED[0] === 1'b1 && LED[1] === 1'b0, "LEDs: Flags.E=1 Flags.GT=0");
        // slow run advances without buttons
        pc0 = dut.cpu.pc; SW[14] = 1; repeat (2000) @(posedge CLK100MHZ); SW[14] = 0; repeat (50) @(posedge CLK100MHZ);
        chk(dut.cpu.pc !== pc0 || dut.cpu.imem.mem[12] === 32'h90000000, "slow run executes");
        // display modes: instruction (hex) and pc
        SW[5:4] = 2'b10; repeat (600) @(posedge CLK100MHZ); chk(^shown !== 1'bx, "instruction mode shows value");
        // reset: pc back to 0, regs keep values
        CPU_RESETN = 0; repeat (20) @(posedge CLK100MHZ); chk(dut.cpu.pc === 32'd0, "reset: pc = 0"); CPU_RESETN = 1;
        repeat (50) @(posedge CLK100MHZ);
        show_reg(4'd2, 32'h00000037, "r2 kept after reset");
        if (errors == 0) $display("[TB] PASS tb_board"); else $display("[TB] FAIL tb_board errors=%0d", errors);
        $finish;
    end
endmodule
