#!/usr/bin/env bash
# "Test the tests": inject ONE deliberate bug into a copy of the RTL, check that the suite detects it.
cd "$(dirname "$0")/.."; ln -sfn single_cycle/Programs Programs; mkdir -p build logs
python3 tools/gen_tests.py >/dev/null
declare -a N F A B
m() { N+=("$1"); F+=("$2"); A+=("$3"); B+=("$4"); }
m "no EX/MEM forwarding to op1 (A)"        ForwardingUnit_Slide.v "wire ex1 = exmem_isWb && (exmem_dest == idex_op1Addr);" "wire ex1 = 1'b0;"
m "no EX/MEM forwarding to op2 (B/store)"  ForwardingUnit_Slide.v "wire ex2 = exmem_isWb && (exmem_dest == idex_op2Addr);" "wire ex2 = 1'b0;"
m "no MEM/WB forwarding to op1 (A)"        ForwardingUnit_Slide.v "wire wb1 = memwb_isWb && (memwb_dest == idex_op1Addr);" "wire wb1 = 1'b0;"
m "no MEM/WB forwarding to op2"            ForwardingUnit_Slide.v "wire wb2 = memwb_isWb && (memwb_dest == idex_op2Addr);" "wire wb2 = 1'b0;"
m "forwarding priority swapped (op1)"      ForwardingUnit_Slide.v "assign fwd1 = ex1 ? 2'b01 : (wb1 ? 2'b10 : 2'b00);" "assign fwd1 = wb1 ? 2'b10 : (ex1 ? 2'b01 : 2'b00);"
m "no register-file write-through bypass"  RegisterFile_Slide.v   "assign op1 = (wrEn && (wrAddr == rdAddr1)) ? wrData : regs[rdAddr1];" "assign op1 = regs[rdAddr1];"
m "no load-use stall"                      HazardDetectionUnit_Slide.v "assign stall       = loadUse && !isBranchTaken;" "assign stall       = 1'b0;"
m "load-use ignores op2 (store data)"      HazardDetectionUnit_Slide.v "(id_usesOp2 && (idex_rd == id_op2Addr))" "1'b0"
m "stall does not hold IF/ID"              HazardDetectionUnit_Slide.v "assign ifid_en     = !stall;" "assign ifid_en     = 1'b1;"
m "taken branch does not flush IF/ID"      HazardDetectionUnit_Slide.v "assign ifid_flush  = isBranchTaken;" "assign ifid_flush  = 1'b0;"
m "taken branch does not bubble ID/EX"     HazardDetectionUnit_Slide.v "assign idex_bubble = isBranchTaken || stall;" "assign idex_bubble = stall;"
m "WB writes aluResult for call (no pc+4)" PipelinedCPU_Slide.v   "memwb_isCall ? pcPlus4_wb : memwb_aluResult;" "memwb_aluResult;"
m "ret jumps to branchTarget, not ra"      PipelinedCPU_Slide.v   "assign branchPC = idex_isRet ? A : idex_branchTarget;" "assign branchPC = idex_branchTarget;"
m "cmp flags updated by every instruction" PipelinedCPU_Slide.v   "else if (idex_isCmp) begin" "else begin"
m "bgt tests Flags.E instead of Flags.GT"  BranchUnit_Slide.v     "(isBgt & flagGT)" "(isBgt & flagE)"
m "ret reads rs1 instead of ra(15)"        PipelinedCPU_Slide.v   "wire [3:0] op1Addr = isRet ? 4'd15 : rs1;" "wire [3:0] op1Addr = rs1;"
m "st reads rs2 instead of rd (no isSt mux)" PipelinedCPU_Slide.v "wire [3:0] op2Addr = isSt  ? rd    : rs2;" "wire [3:0] op2Addr = rs2;"
m "store data not forwarded to EX/MEM"     PipelinedCPU_Slide.v   ".op2_in(op2_fwd)" ".op2_in(idex_op2)"
m "branch offset not scaled by 4"          PipelinedCPU_Slide.v   "parameter BRANCH_SHIFT = 2" "parameter BRANCH_SHIFT = 0"
SRTL=""; killed=0; tot=${#N[@]}
for i in $(seq 0 $((tot-1))); do
  rm -rf build/mut && mkdir -p build/mut && cp rtl/*.v build/mut/
  python3 - "${F[$i]}" "${A[$i]}" "${B[$i]}" <<'PY' || { echo "pattern error in mutant $i"; continue; }
import sys
f,a,b=sys.argv[1:4]; p='build/mut/'+f; s=open(p).read(); assert a in s, "pattern not found: "+a
open(p,'w').write(s.replace(a,b,1))
PY
  iverilog -g2005 -o build/mut.vvp tb/tb_slide.v build/mut/*.v $SRTL 2>/dev/null
  nd=0; for t in $(cat tests/list.txt); do vvp build/mut.vvp +PROG=tests/$t.hex +REF=tests/$t | grep -q FAIL && nd=$((nd+1)); done
  nr=0; for s in $(seq 1 60); do python3 tools/gen_random.py $s build/mr full; vvp build/mut.vvp +PROG=build/mr.hex +REF=build/mr | grep -q FAIL && nr=$((nr+1)); done
  if [ $nd -gt 0 ] || [ $nr -gt 0 ]; then s=KILLED; killed=$((killed+1)); else s=SURVIVED; fi
  printf "%-9s %-44s directed_failing=%2d/11 random_failing=%2d/60\n" $s "${N[$i]}" $nd $nr
done
echo "mutants killed: $killed / $tot"; rm -f Programs
