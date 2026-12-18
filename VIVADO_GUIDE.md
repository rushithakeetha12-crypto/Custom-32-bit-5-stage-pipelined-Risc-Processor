# Vivado guide — Nexys A7-100T (xc7a100tcsg324-1)

## What was wrong in the first version, and what is fixed
| Problem (would show up in Vivado) | Fix in this version |
|---|---|
| Instruction memory read `Programs/Program_1.hex` with `$readmemh` at a relative path → Vivado "cannot open file" in synthesis **and** simulation | The program is **embedded in `rtl/InstructionMemory_Slide.v`** (explicit initial values). No file is read anywhere in the design. |
| Data memory came from `single_cycle/Data_Memory.v` (has `$display`, other files pulled into the project, wrong top auto-selected) | `rtl/DataMemory_Slide.v`: same behaviour, self-contained. **Nothing from `single_cycle/` is needed.** |
| `/` and `%` on variable operands in the ALU | Explicit 32-iteration restoring divider (`function`) — plain Verilog-2001, any tool. Verified against 5000 random + edge cases. |
| Testbenches used `+PROG=` plusargs, external `.hex/.exp` files, `ref` (a SystemVerilog keyword) | New **self-contained testbench** `tb/vivado/tb_vivado_all.v` (no files, no plusargs, Verilog-2001). The Icarus-only testbenches (`tb/tb_*.v`) are **not** part of the Vivado project. |
| XDC: `get_pins div_cnt_reg[4]/Q` is a Tcl error (`[4]` is command substitution) | `get_pins {div_cnt_reg[4]/Q}` + `set_false_path` for the slow board I/O |
| Default simulation runtime in Vivado is 1000 ns → testbench never reached its verdict | `create_vivado_project.tcl` sets `xsim.simulate.runtime = all` |
| Several tops / extra testbenches / duplicate modules in one project | The Tcl script adds exactly the right files to the right filesets |

## Quick start (recommended)
1. Unzip. Open Vivado (2019.1 or newer), Tcl console: `cd <unzipped folder>` then `source create_vivado_project.tcl`
   (or `vivado -mode batch -source create_vivado_project.tcl`). It creates `vivado_proj/` with part `xc7a100tcsg324-1`.
2. **Simulation 1 – CPU regression:** Flow Navigator → *Run Simulation → Run Behavioral Simulation* (set `sim_1`).
   Expected console line: `[TB] ALL 71 TESTS PASSED`.
3. **Simulation 2 – board wrapper:** *Settings → Simulation → Simulation Set → `sim_board`*, run. Expected: `[TB] PASS tb_board`.
4. *Run Synthesis → Run Implementation → Generate Bitstream* (top = `Nexys_A7_Top`, already set), then program the board.

### Manual setup (if you don't use the script)
* **Design sources:** `rtl/*.v` (13 files) + `board/Nexys_A7_Top.v`. Top = `Nexys_A7_Top`.
* **Constraints:** `board/nexys_a7_100t.xdc`.
* **Simulation sources:** `tb/vivado/tb_vivado_all.v` (top `tb_vivado_all`) — or `board/tb_board.v` (top `tb_board`) for the board test. Set *Run time* to `all` (or type `run all`).
* **Do NOT add:** `single_cycle/*`, `tb/tb_*.v`, `board/sim/unisim_models.v` (Icarus-only BUFG model), `board/*.hex|txt`.

## Using the board
| Control | Function |
|---|---|
| `CPU_RESETN` (red button) | reset CPU: pc = 0, pipeline cleared, flags cleared (registers/memory keep values) |
| `SW[15]` | RUN fast (3.125 MHz) |
| `SW[14]` | RUN slow (~3 steps/s, readable on the display) |
| both off | PAUSED — press `BTNR` for **one clock step** |
| `SW[5:4]` | display: `00` register `r[SW[3:0]]`, `01` pc, `10` instruction being fetched, `11` EX/MA aluResult |
| `SW[3:0]` | register number for mode `00` |
| LEDs | `[0]` Flags.E `[1]` Flags.GT `[2]` stall `[3]` isBranchTaken `[4]` clock enabled `[5]` reset `[7:6]` display mode `[15:8]` pc[9:2] |

The demo program (`board/program_listing.txt`) sums 1..10, stores/loads it, calls a function and halts. Fast-run, then look at
`r2 = 00000037`, `r5 = 0000006E`, `r7 = 0000006F`, `r15 = 0000002C`; LEDs 0 = on, 1 = off.
**Your own program:** `python3 tools/make_imem.py your.hex rtl/InstructionMemory_Slide.v` (256 words max; the hex may contain `//` comments), then re-synthesise.

## If Vivado still complains
| Message | Meaning / fix |
|---|---|
| `[Place 30-...]` / DRC about BUFG → BUFGCE | In `board/Nexys_A7_Top.v` set `USE_GATING = 0` (CPU free-runs at 3.125 MHz; pause/step/slow no longer work). |
| Negative slack on `cpu_base_clk` (WNS < 0) | The combinational EX stage (divider) is too slow for 3.125 MHz. Set `CPU_DIV_BITS = 6` in `Nexys_A7_Top.v` **and** in the XDC change `-divide_by 32` → `64` and `{div_cnt_reg[4]/Q}` → `{div_cnt_reg[5]/Q}`. |
| `[Constraints 18-...] get_pins ... no valid objects` | The register name changed; in the Synthesized Design run `get_pins -hier div_cnt_reg*/Q` and use that name in the XDC. |
| pin / package error in the XDC | Compare with Digilent's `Nexys-A7-100T-Master.xdc` (names used here: E3 clock, C12 reset, M17 BTNR, SW J15…V10, LED H17…V11, seg T10…H15, AN J17…U13). |
| `[Synth 8-...] ... readmem` | Not possible any more (no `$readmemh` in the design). If you see it you are using an old file — re-extract the zip. |
| Simulation prints nothing / stops at 1000 ns | Type `run all` in the Tcl console (the script already sets the runtime to `all`). |
| `Multiple top` / "module X already defined" | A file from `single_cycle/` or `tb/` was added to the project — remove it (see *Do NOT add*). |

If you send me the **exact text** of any remaining error message I can fix it directly.

## What was and wasn't verified
Verified here (no Vivado available): Icarus Verilog 12 (strict `-g2001` for the Vivado testbench, run from an unrelated folder with only the RTL),
Verilator 5.020 `-Wall` lint (no width / latch / driver issues), Yosys 0.33 `synth_xilinx` of `Nexys_A7_Top` (0 problems; ~4.5k LUT, ~570 FF,
3 DSP48E1, 48 LUT-RAMs ≈ 7% of the device), plus the full regression in `logs/`. **Not verified:** actual Vivado synthesis/implementation,
timing closure (WNS), bitstream and behaviour on the real board.
