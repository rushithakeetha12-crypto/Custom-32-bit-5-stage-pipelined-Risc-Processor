`timescale 1ns/1ps
// Board top for Digilent Nexys A7-100T (Artix-7 xc7a100tcsg324-1) around PipelinedCPU_Slide.
//
//  CPU clock : 100 MHz / 2^CPU_DIV_BITS  (default 100 MHz / 32 = 3.125 MHz) through a BUFG, then gated by a BUFGCE
//              so the CPU can be paused / single-stepped / slow-run without any change to the CPU RTL.
//  SW[15]    : RUN  fast  (3.125 MHz)
//  SW[14]    : RUN  slow  (~3 steps per second, visible on the display)      (SW[15] has priority)
//  both off  : PAUSED - press BTNR (right button) for ONE clock step
//  CPU_RESETN: red button, resets the CPU (pc = 0, pipeline cleared, flags cleared; registers/memories keep their values)
//  Display (8 digits, hex):  SW[5:4] = 00 : register r[SW[3:0]]     01 : pc     10 : instruction being fetched
//                                      11 : EX/MA aluResult
//  LEDs : [0] Flags.E  [1] Flags.GT  [2] load-use stall  [3] isBranchTaken  [4] cpu clock enabled  [5] reset
//         [15:8] pc[9:2] (instruction index)   [7:6] = display mode (SW[5:4])
module Nexys_A7_Top #(
    parameter CPU_DIV_BITS  = 5,     // CPU base clock = 100 MHz / 2**CPU_DIV_BITS
    parameter SLOW_BITS     = 20,    // slow-run step rate = base clock / 2**SLOW_BITS (~3 Hz)
    parameter LOCK_BITS     = 16,    // step-button lockout (debounce)
    parameter REF_BITS      = 18,    // display refresh divider (digit scan ~ 100 MHz / 2**(REF_BITS-3))
    parameter USE_GATING    = 1      // 1: BUFGCE gating gives pause / single-step / slow run (normal).
                                     // 0: CPU free-runs on the divided clock (fallback if a tool objects to BUFG->BUFGCE cascade)
)(
    input         CLK100MHZ,
    input         CPU_RESETN,
    input  [15:0] SW,
    input         BTNR,
    output [15:0] LED,
    output [6:0]  SEG,      // {CG,CF,CE,CD,CC,CB,CA}, active low
    output        DP,
    output [7:0]  AN        // active low
);
    // ---------------------------------------------------------------- clock generation
    (* DONT_TOUCH = "true" *) reg [CPU_DIV_BITS-1:0] div_cnt = 0;   // keeps the name div_cnt_reg[...] used by the XDC
    always @(posedge CLK100MHZ) div_cnt <= div_cnt + 1'b1;
    wire div_raw = div_cnt[CPU_DIV_BITS-1];
    wire div_clk;
    BUFG u_bufg_div(.I(div_raw), .O(div_clk));

    // ---------------------------------------------------------------- run / step control (div_clk domain)
    reg [2:0] sw_sync_fast = 0, sw_sync_slow = 0, btn_sync = 0;
    always @(posedge div_clk) begin
        sw_sync_fast <= {sw_sync_fast[1:0], SW[15]};
        sw_sync_slow <= {sw_sync_slow[1:0], SW[14]};
        btn_sync     <= {btn_sync[1:0], BTNR};
    end
    wire run_fast = sw_sync_fast[2];
    wire run_slow = sw_sync_slow[2];

    reg [SLOW_BITS-1:0] slow_cnt = 0;
    always @(posedge div_clk) slow_cnt <= slow_cnt + 1'b1;
    wire slow_tick = &slow_cnt;

    reg [LOCK_BITS-1:0] lock_cnt = 0;
    reg                 step_pulse = 0;
    always @(posedge div_clk) begin
        step_pulse <= 1'b0;
        if (lock_cnt != 0) lock_cnt <= lock_cnt - 1'b1;
        else if (btn_sync[2]) begin step_pulse <= 1'b1; lock_cnt <= {LOCK_BITS{1'b1}}; end
    end

    reg ce_q = 1'b0;                                   // clock enable for the CPU clock (affects the NEXT edge)
    always @(posedge div_clk) ce_q <= run_fast | (run_slow & slow_tick) | step_pulse;

    wire cpu_clk;
    generate
        if (USE_GATING != 0) begin : g_gate
            BUFGCE u_bufgce_cpu(.I(div_clk), .CE(ce_q), .O(cpu_clk));
        end else begin : g_free
            assign cpu_clk = div_clk;
        end
    endgenerate

    // ---------------------------------------------------------------- reset: asynchronous assert, synchronous release
    reg [1:0] rst_sync = 2'b11;
    always @(posedge div_clk or negedge CPU_RESETN)
        if (!CPU_RESETN) rst_sync <= 2'b11;
        else             rst_sync <= {rst_sync[0], 1'b0};
    wire cpu_reset = rst_sync[1];

    // ---------------------------------------------------------------- the processor
    wire [31:0] dbg_regData, dbg_pc, dbg_instr, dbg_alu;
    wire        dbg_flagE, dbg_flagGT, dbg_stall, dbg_taken;
    PipelinedCPU_Slide #(.BRANCH_SHIFT(2)) cpu(
        .clk(cpu_clk), .reset(cpu_reset),
        .dbg_regAddr(SW[3:0]), .dbg_regData(dbg_regData), .dbg_pc(dbg_pc), .dbg_instr(dbg_instr),
        .dbg_aluResult(dbg_alu), .dbg_flagE(dbg_flagE), .dbg_flagGT(dbg_flagGT),
        .dbg_stall(dbg_stall), .dbg_branchTaken(dbg_taken));

    // ---------------------------------------------------------------- display (100 MHz domain; CPU values are sampled asynchronously)
    reg [31:0] disp = 0;
    always @(posedge CLK100MHZ)
        case (SW[5:4])
            2'b00: disp <= dbg_regData;
            2'b01: disp <= dbg_pc;
            2'b10: disp <= dbg_instr;
            default: disp <= dbg_alu;
        endcase

    reg [REF_BITS-1:0] ref_cnt = 0;
    always @(posedge CLK100MHZ) ref_cnt <= ref_cnt + 1'b1;
    wire [2:0] dig = ref_cnt[REF_BITS-1:REF_BITS-3];
    reg  [3:0] nib;
    always @(*) case (dig)
        3'd0: nib = disp[3:0];   3'd1: nib = disp[7:4];   3'd2: nib = disp[11:8];  3'd3: nib = disp[15:12];
        3'd4: nib = disp[19:16]; 3'd5: nib = disp[23:20]; 3'd6: nib = disp[27:24]; default: nib = disp[31:28];
    endcase
    reg [6:0] seg_r;
    always @(*) case (nib)                       // {g,f,e,d,c,b,a}, 0 = lit
        4'h0: seg_r = 7'b1000000; 4'h1: seg_r = 7'b1111001; 4'h2: seg_r = 7'b0100100; 4'h3: seg_r = 7'b0110000;
        4'h4: seg_r = 7'b0011001; 4'h5: seg_r = 7'b0010010; 4'h6: seg_r = 7'b0000010; 4'h7: seg_r = 7'b1111000;
        4'h8: seg_r = 7'b0000000; 4'h9: seg_r = 7'b0010000; 4'hA: seg_r = 7'b0001000; 4'hB: seg_r = 7'b0000011;
        4'hC: seg_r = 7'b1000110; 4'hD: seg_r = 7'b0100001; 4'hE: seg_r = 7'b0000110; default: seg_r = 7'b0001110;
    endcase
    assign SEG = seg_r;
    assign DP  = 1'b1;
    assign AN  = ~(8'b1 << dig);

    assign LED = {dbg_pc[9:2], SW[5:4], cpu_reset, ce_q, dbg_taken, dbg_stall, dbg_flagGT, dbg_flagE};
endmodule
