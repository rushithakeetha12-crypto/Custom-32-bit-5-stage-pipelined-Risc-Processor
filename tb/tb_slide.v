`timescale 1ns/1ps
// Trace-based self-checking testbench for PipelinedCPU_Slide.
//   +PROG=<hex>  program     +REF=<prefix>  reference files written by the independent ISS:
//   <prefix>.exp (16 regs, 256 memory words, Flags.E, Flags.GT), .meta (stalls, flushes, cycles),
//   .rtr / .mtr (ordered register-write and memory-write commit streams).
// Checks: commit streams (order, count, values), final registers / memory / flags, stall count, flush count,
// no commit by a NOP/bubble, no X on PC.
module tb_slide;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;
    PipelinedCPU_Slide pp(.clk(clk), .reset(reset));

    reg [39:0] rtr [0:1023]; reg [39:0] mtr [0:1023]; reg [31:0] exp [0:273]; reg [31:0] meta [0:2];
    reg [8*200-1:0] prog, refp, f_exp, f_meta, f_rtr, f_mtr;
    integer i, errors = 0, cyc = 0, rn = 0, mn = 0, stalls = 0, flushes = 0, last = 0, nopc = 0, ncyc;

    always @(posedge clk) if (!reset) begin
        cyc = cyc + 1;
        if (pp.wb_en) begin
            if (rn < 1023 && rtr[rn + 1] !== {4'h0, pp.wb_dest, pp.wb_data}) begin errors = errors + 1;
                $display("[TB] reg commit #%0d: got r%0d=%h expected %h", rn, pp.wb_dest, pp.wb_data, rtr[rn + 1]); end
            rn = rn + 1; last = cyc;
        end
        if (pp.exmem_isSt) begin
            if (mn < 1023 && mtr[mn + 1] !== {pp.exmem_aluResult[9:2], pp.exmem_op2}) begin errors = errors + 1;
                $display("[TB] mem commit #%0d: got [%0d]=%h expected %h", mn, pp.exmem_aluResult[9:2], pp.exmem_op2, mtr[mn + 1]); end
            mn = mn + 1; last = cyc;
        end
        if ((pp.wb_en && pp.memwb_instruction == 32'h68000000) || (pp.exmem_isSt && pp.exmem_instruction == 32'h68000000)) nopc = nopc + 1;
        if (pp.stall) stalls = stalls + 1;
        if (pp.isBranchTaken) flushes = flushes + 1;
        if ((^pp.pc) === 1'bx) begin errors = errors + 1; $display("[TB] X on pc"); end
    end

    initial begin
        if (!$value$plusargs("PROG=%s", prog)) begin $display("[TB] need +PROG"); $finish; end
        if (!$value$plusargs("REF=%s", refp))   begin $display("[TB] need +REF");  $finish; end
        $sformat(f_exp, "%0s.exp", refp); $sformat(f_meta, "%0s.meta", refp);
        $sformat(f_rtr, "%0s.rtr", refp); $sformat(f_mtr, "%0s.mtr", refp);
        #1;
        for (i = 0; i < 256; i = i + 1) pp.imem.mem[i] = 32'h68000000;
        $readmemh(prog, pp.imem.mem); $readmemh(f_exp, exp); $readmemh(f_meta, meta);
        $readmemh(f_rtr, rtr); $readmemh(f_mtr, mtr);
        ncyc = meta[2];
        #2 reset = 0;
        repeat (ncyc) @(posedge clk);
        #1;
        if (rn !== rtr[0]) begin errors = errors + 1; $display("[TB] register commits: %0d, expected %0d", rn, rtr[0]); end
        if (mn !== mtr[0]) begin errors = errors + 1; $display("[TB] memory commits: %0d, expected %0d", mn, mtr[0]); end
        for (i = 0; i < 16; i = i + 1)  if (pp.regfile.regs[i] !== exp[i])       begin errors = errors + 1; $display("[TB] r%0d = %h expected %h", i, pp.regfile.regs[i], exp[i]); end
        for (i = 0; i < 256; i = i + 1) if (pp.dmem.mem[i]    !== exp[16 + i])   begin errors = errors + 1; $display("[TB] mem[%0d] = %h expected %h", i, pp.dmem.mem[i], exp[16 + i]); end
        if (pp.flagE  !== exp[272][0]) begin errors = errors + 1; $display("[TB] Flags.E  = %b expected %b", pp.flagE,  exp[272][0]); end
        if (pp.flagGT !== exp[273][0]) begin errors = errors + 1; $display("[TB] Flags.GT = %b expected %b", pp.flagGT, exp[273][0]); end
        if (stalls  !== meta[0]) begin errors = errors + 1; $display("[TB] load-use stalls = %0d expected %0d", stalls,  meta[0]); end
        if (flushes !== meta[1]) begin errors = errors + 1; $display("[TB] branch flushes = %0d expected %0d", flushes, meta[1]); end
        if (nopc != 0) begin errors = errors + 1; $display("[TB] %0d commits by NOP/bubble", nopc); end
        if (errors == 0) $display("[TB] PASS stalls=%0d flushes=%0d reg_commits=%0d mem_commits=%0d last_commit_cycle=%0d", stalls, flushes, rn, mn, last);
        else             $display("[TB] FAIL errors=%0d", errors);
        $finish;
    end
endmodule
