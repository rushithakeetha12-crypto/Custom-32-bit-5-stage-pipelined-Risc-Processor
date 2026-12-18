# Five Stage Pipeline SimpleRISC — implemented exactly as the slide

![microarchitecture](pipelined_microarchitecture.svg)

The RTL in `rtl/` follows the slide block for block (names in `code font` are the slide's):

| Stage | Slide blocks implemented | Module |
|---|---|---|
| IF | `pc`, `pc + 4`, mux (`isBranchTaken`: 1 = `branchPC`, 0 = `pc+4`), instruction memory, **IF/ID**: `pc`, `instruction` | `PipelinedCPU_Slide`, `InstructionMemory_Slide` (program embedded), `IF_ID_Reg` |
| OF/ID | `rd/rs2` mux (`isSt`), `ra(15)/rs1` mux (`isRet`), register file (`op1`, `op2`), "Immediate and branch target" (`immx`, `branchTarget`), `immx/op2` mux (`isImmediate`) → `B`, control unit, **ID/EX**: `pc`, `branchTarget`, `B`, `A`, `op2`, `instruction`, `control` | `ControlUnit_Slide`, `RegisterFile_Slide`, `ImmBranchTarget`, `ID_EX_Reg_Slide` |
| EX | ALU (`aluSignals`), `flags`, branch unit (`isBeq`, `isBgt`, `isUBranch`), `branchPC` mux (`isRet`: 0 = `branchTarget`, 1 = `A`), `isBranchTaken`, **EX/MA**: `pc`, `aluResult`, `op2`, `instruction`, `control` | `ALU_Slide`, `BranchUnit_Slide`, `EX_MEM_Reg_Slide` |
| MA | memory unit (`mar`, `mdr`), data memory (`isLd`, `isSt`), **MA/RW**: `pc`, `ldResult`, `aluResult`, `instruction`, `control` | `DataMemory_Slide` (same behaviour as your original `DataMemory`, self-contained), `MEM_WB_Reg_Slide` |
| RW | `4 + pc`, 3-way mux `10` = pc+4 (call) / `01` = `ldResult` (`isLd`) / `00` = `aluResult`, `rd / ra(15)` mux (`isCall`), `isWb` → register file | `PipelinedCPU_Slide` |

ISA/encoding (slide): 21 instructions, 16 registers (r14 = sp, r15 = ra), flags `Flags.E`, `Flags.GT`;
branch format `op[31:27] offset[26:0]`, register format `op I rd[25:22] rs1[21:18] rs2[17:14]`, immediate format `… imm[17:0]`.

## What had to be added (a pipeline cannot work without it)
The slide shows the five stages but no hazard logic. Added, drawn in colour on the diagram:
* **Forwarding unit** — EX/MA → EX and RW → EX paths into `A` and `op2` (and so into `B` for register-format instructions and into the store data). Priority: EX/MA before RW.
* **Register-file write-through bypass** — a value being written in RW is visible to the ID read ports in the same cycle.
* **Hazard detection unit** — load-use: 1-cycle stall (PC and IF/ID held) + bubble into ID/EX. It checks only operands an instruction really reads (e.g. `mov`/`not` ignore `rs1`, `st` reads `rd`, `ret` reads `ra`).
* **Flush on `isBranchTaken`** (b, beq, bgt, call, ret — all resolved in EX): PC ← `branchPC`; IF/ID and ID/EX become NOP/bubble (2-cycle penalty, predict-not-taken). Bubbles have all controls = 0, so nothing wrong-path can write a register, memory or the flags.
* Flags are a register written by `cmp` in EX and read by the branch unit; a `beq/bgt` directly behind a `cmp` sees the new flags.

## ASSUMPTIONS (the slides do not define these — please check them against your course notes)
1. **Branch offset is in words**: `branchTarget = pc + (sign-extended offset27 << 2)`. Parameter `BRANCH_SHIFT` (top module) = 2; set 0 for byte offsets.
2. `imm` = sign-extended 18 bits (no `u`/`h` modifiers). `ld`/`st` always use the immediate; address = `rs1 + imm`; `st rd, imm[rs1]` stores `regs[rd]`.
3. `not rd, op2` = `~op2`; `mov rd, op2` = `op2` (register or immediate form); shifts use the low 5 bits of `op2`.
4. `cmp rs1, op2`: `Flags.E = (A == B)`, `Flags.GT = (A > B)` **signed**; only `cmp` writes the flags.
5. `div`/`mod` are **unsigned** (as in your ALU.v), computed by an explicit restoring-divider function; division/modulo by zero returns 0 (your ALU.v infers a latch there).
6. `call`: `r15 = pc + 4` then jump; `ret`: `pc = r15`. Opcodes 21–31 are treated as `nop`.
7. `nop` = `0x68000000` (opcode 01101), as in the original.

## Differences from your ORIGINAL single-cycle RTL (kept untouched in `single_cycle/`)
The original RTL does not implement the slide: `beq/bgt` compare registers taken from the `rs1/rs2` fields that overlap the offset, `cmp/call/ret` are no-ops,
`not` computes `~rs1`, `mov` is immediate-only, offsets are unscaled bytes. Therefore the pipeline is verified
* against an **independent reference model of the slide ISA** for everything (`tools/simplerisc.py`), and
* **lock-step against your original single-cycle CPU** for the instructions whose meaning is identical (ALU ops except `not`, `mov` immediate, `ld`, `st`): your `Program_1/3/4.hex` and 500 random programs.
`Program_2.hex` (uses `not`) and `Program_5.hex` (branches) mean something different under the slide ISA, so they are not compared lock-step.
(`Program_2` line 5 encodes `not r5, r1`-by-`rs2`, matching its comment `~R1`; the original RTL computed `~r0`.)
