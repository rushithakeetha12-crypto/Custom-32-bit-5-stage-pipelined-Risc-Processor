`timescale 1ns/1ps
// Reset behaviour: power-on state, reset asserted mid-run while a STORE is in MEM (must not commit; all
// stages become bubbles; pc = 0; flags cleared), restart and correct final state.
module tb_reset_slide;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;
    PipelinedCPU_Slide pp(.clk(clk), .reset(reset));
    integer errors = 0, i, commits_in_reset = 0;
    task chk(input c, input [255:0] m); if (!c) begin errors = errors + 1; $display("[TB] CHECK FAILED: %0s", m); end endtask
    task bubbles; begin
        chk(pp.pc === 32'd0, "pc == 0");
        chk(pp.ifid_instruction === 32'h68000000, "IF/ID holds NOP");
        chk(pp.idex_instruction === 32'h68000000 && !pp.idex_isWb && !pp.idex_isSt && !pp.idex_isLd && !pp.idex_isUBranch &&
            !pp.idex_isBeq && !pp.idex_isBgt && !pp.idex_isCmp && !pp.idex_isCall && !pp.idex_isRet, "ID/EX is a bubble");
        chk(!pp.exmem_isWb && !pp.exmem_isSt && !pp.exmem_isLd && !pp.exmem_isCall, "EX/MEM has no controls");
        chk(!pp.memwb_isWb && !pp.memwb_isLd && !pp.memwb_isCall, "MEM/WB has no controls");
        chk(pp.flagE === 1'b0 && pp.flagGT === 1'b0, "flags cleared");
    end endtask
    always @(posedge clk) if (reset && (pp.wb_en || pp.exmem_isSt)) commits_in_reset = commits_in_reset + 1;
    initial begin
        #1;
        for (i = 0; i < 256; i = i + 1) pp.imem.mem[i] = 32'h68000000;
        pp.imem.mem[0] = 32'h4C400005;  // mov r1,5
        pp.imem.mem[1] = 32'h4C800007;  // mov r2,7
        pp.imem.mem[2] = 32'h00C48000;  // add r3,r1,r2   = 12
        pp.imem.mem[3] = 32'h7CC00000;  // st  r3,0[r0]
        pp.imem.mem[4] = 32'h75000000;  // ld  r4,0[r0]
        pp.imem.mem[5] = (5'd0 << 27) | (5 << 22) | (4 << 18) | (1 << 14);   // add r5,r4,r1 = 17 (load-use stall)
        pp.imem.mem[6] = (5'd5 << 27) | (1 << 18) | (2 << 14);               // cmp r1,r2 (sets GT=0,E=0 -> flags stay 0)
        pp.imem.mem[7] = (5'd5 << 27) | (2 << 18) | (1 << 14);               // cmp r2,r1 (GT=1)
        bubbles;                                  // power-on state (reset high since t=0)
        #2 reset = 0;
        repeat (6) @(posedge clk); #1;
        chk(pp.exmem_isSt === 1'b1 && pp.exmem_instruction === 32'h7CC00000, "store is in MEM before reset");
        chk(pp.dmem.mem[0] === 32'd0, "store not yet committed");
        @(negedge clk); reset = 1;                // asynchronous assert mid-run
        #1 bubbles;
        repeat (2) @(posedge clk); #1 bubbles;
        chk(pp.dmem.mem[0] === 32'd0, "in-flight store killed by reset");
        chk(commits_in_reset == 0, "no commit while reset held");
        @(negedge clk); reset = 0;
        repeat (30) @(posedge clk); #1;
        chk(pp.regfile.regs[3] === 32'd12 && pp.dmem.mem[0] === 32'd12, "r3, mem[0] after restart");
        chk(pp.regfile.regs[5] === 32'd17, "r5 = 17 after restart");
        chk(pp.flagGT === 1'b1 && pp.flagE === 1'b0, "flags after restart");
        if (errors == 0) $display("[TB] PASS tb_reset_slide"); else $display("[TB] FAIL tb_reset_slide errors=%0d", errors);
        $finish;
    end
endmodule
