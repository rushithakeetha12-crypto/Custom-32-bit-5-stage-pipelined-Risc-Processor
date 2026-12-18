`timescale 1ns/1ps
// Lock-step comparison with the ORIGINAL single-cycle CPU for programs whose meaning is identical in both
// (ALU add/sub/mul/div/mod/and/or/shifts, mov imm, ld, st; no cmp/branches/call/ret/not/reg-mov).
// Compares ordered register-write and memory-write streams and the final state.
module tb_compare_orig;
    reg clk = 0, reset = 1;
    always #5 clk = ~clk;
    SingleCycleCPU       sc(.clk(clk), .reset(reset));
    PipelinedCPU_Slide   pp(.clk(clk), .reset(reset));
    reg [8*200-1:0] prog; integer cycles, i, errors = 0, cyc = 0, s_last = 0, p_last = 0;
    reg [35:0] s_r [0:1023]; reg [39:0] s_m [0:1023]; reg [35:0] p_r [0:1023]; reg [39:0] p_m [0:1023];
    integer s_rn = 0, s_mn = 0, p_rn = 0, p_mn = 0;
    always @(posedge clk) if (!reset) begin
        cyc = cyc + 1;
        if (sc.regWrite) begin s_r[s_rn] = {sc.rd, sc.write_data}; s_rn = s_rn + 1; s_last = cyc; end
        if (sc.memWrite) begin s_m[s_mn] = {sc.alu_result[9:2], sc.store_data}; s_mn = s_mn + 1; s_last = cyc; end
        if (pp.wb_en)     begin p_r[p_rn] = {pp.wb_dest, pp.wb_data}; p_rn = p_rn + 1; p_last = cyc; end
        if (pp.exmem_isSt) begin p_m[p_mn] = {pp.exmem_aluResult[9:2], pp.exmem_op2}; p_mn = p_mn + 1; p_last = cyc; end
    end
    initial begin
        if (!$value$plusargs("PROG=%s", prog)) prog = "single_cycle/Programs/Program_1.hex";
        if (!$value$plusargs("CYCLES=%d", cycles)) cycles = 200;
        #1;
        for (i = 0; i < 256; i = i + 1) begin sc.imem.mem[i] = 32'h68000000; pp.imem.mem[i] = 32'h68000000; end
        $readmemh(prog, sc.imem.mem); $readmemh(prog, pp.imem.mem);
        #2 reset = 0;
        repeat (cycles) @(posedge clk);
        #1;
        if (s_rn !== p_rn) begin errors = errors + 1; $display("[TB] reg-commit count single=%0d pipe=%0d", s_rn, p_rn); end
        for (i = 0; i < s_rn && i < p_rn; i = i + 1) if (s_r[i] !== p_r[i]) begin errors = errors + 1; $display("[TB] reg-commit #%0d single=%h pipe=%h", i, s_r[i], p_r[i]); end
        if (s_mn !== p_mn) begin errors = errors + 1; $display("[TB] mem-commit count single=%0d pipe=%0d", s_mn, p_mn); end
        for (i = 0; i < s_mn && i < p_mn; i = i + 1) if (s_m[i] !== p_m[i]) begin errors = errors + 1; $display("[TB] mem-commit #%0d single=%h pipe=%h", i, s_m[i], p_m[i]); end
        for (i = 0; i < 16; i = i + 1)  if (sc.regfile.regs[i] !== pp.regfile.regs[i]) begin errors = errors + 1; $display("[TB] r%0d single=%h pipe=%h", i, sc.regfile.regs[i], pp.regfile.regs[i]); end
        for (i = 0; i < 256; i = i + 1) if (sc.dmem.mem[i] !== pp.dmem.mem[i])        begin errors = errors + 1; $display("[TB] mem[%0d] single=%h pipe=%h", i, sc.dmem.mem[i], pp.dmem.mem[i]); end
        if (errors == 0) $display("[TB] PASS reg_commits=%0d mem_commits=%0d single_last_cycle=%0d pipe_last_cycle=%0d", s_rn, s_mn, s_last, p_last);
        else             $display("[TB] FAIL errors=%0d", errors);
        $finish;
    end
endmodule
