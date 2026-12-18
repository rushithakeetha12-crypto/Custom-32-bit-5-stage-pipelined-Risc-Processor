# SimpleRISC — 32-bit 5-stage pipelined processor, exactly as the slide microarchitecture

```
rtl/            slide-exact pipeline, self-contained (14 files): PipelinedCPU_Slide (CPU top) + ControlUnit_Slide, RegisterFile_Slide,
                ImmBranchTarget, ALU_Slide, BranchUnit_Slide, IF_ID_Reg, ID_EX_Reg_Slide, EX_MEM_Reg_Slide, MEM_WB_Reg_Slide,
                InstructionMemory_Slide (program embedded), DataMemory_Slide, ForwardingUnit_Slide, HazardDetectionUnit_Slide
board/          Nexys_A7_Top.v (board top), nexys_a7_100t.xdc, program.hex / program_listing.txt, tb_board.v
tb/vivado/      tb_vivado_all.v  - self-contained Vivado simulation testbench (71 tests, no files)
single_cycle/   your original design, untouched (only used by the Icarus lock-step comparison, NOT part of the Vivado project)
tb/             Icarus-only testbenches: tb_slide.v, tb_compare_orig.v, tb_reset_slide.v, tb_alu_div.v
create_vivado_project.tcl   one-command Vivado project      VIVADO_GUIDE.md   steps, board usage, error table
tests/          11 directed programs (.hex with comments) + reference files (.exp .meta .rtr .mtr) from the reference model
tools/          simplerisc.py (assembler + independent ISA model), gen_tests.py, gen_random.py, make_diagram.py
scripts/        run_all.sh, mutation_test.sh          logs/  results          docs/  diagram + DATAPATH.md
```
**Vivado:** see `VIVADO_GUIDE.md` (`source create_vivado_project.tcl`). CPU top = `PipelinedCPU_Slide` (parameter `BRANCH_SHIFT`), board top = `Nexys_A7_Top`.
Run: `scripts/run_all.sh [n_full_random] [n_subset_random]` (needs iverilog, python3).  **Read `docs/DATAPATH.md` — it lists the assumptions.**

## Results (all executed with Icarus Verilog 12.0; see `logs/`)
| Check | Result |
|---|---|
| Directed tests: ALU reg/imm, cmp/flags, beq/bgt taken/not taken, b, call/ret (incl. link bypass, `mov r15`→`ret` forwarding, `ld r15`→`ret` stall), RAW forwarding at distance 1/2/3, load-use stalls (ALU operand, store data, address, cmp, ret), flush of wrong-path instructions, div/0 | 11 / 11 pass (registers, 256 memory words, flags, stall count, flush count, ordered commit streams) |
| Reset (power-on, mid-run with a `st` in MEM, flags cleared, restart) | pass |
| Lock-step with the original single-cycle CPU (ALU/mov-imm/ld/st) | Program_1/3/4 pass; 500 / 500 random programs pass |
| 1000 random full-ISA programs vs the reference model (hazard-dense; commit order, final state, exact stall & flush counts) | 1000 / 1000 pass |
| Mutation test: 19 injected bugs (forwarding paths, priority, bypass, stall, flush, call link, ret, flags, isSt/isRet muxes, offset scaling) | 19 / 19 detected |
| Self-contained Vivado testbench `tb_vivado_all.v` (71 tests; strict Verilog-2001; run from an unrelated folder) | `[TB] ALL 71 TESTS PASSED` |
| ALU divider/modulo (explicit restoring divider) | 5000 random + edge cases pass |
| Board wrapper simulation (7-segment decode, run/pause/step/reset) | pass |
| Verilator `-Wall` lint / Yosys `synth_xilinx` of the board top | no width/latch/driver problems / 0 problems, ~4.5k LUT, 3 DSP |

Not done: actual Vivado synthesis/implementation/timing and testing on the physical board (no Vivado here), so no fmax and no wall-clock speed-up figure. Cycle counts: `logs/performance.txt`
(1000 branch-heavy random programs: CPI 1.335 vs 1.000 for the single-cycle machine).
