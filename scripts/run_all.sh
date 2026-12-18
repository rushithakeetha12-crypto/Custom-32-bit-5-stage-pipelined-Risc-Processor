#!/usr/bin/env bash
# usage: scripts/run_all.sh [n_random_full] [n_random_subset]     needs iverilog/vvp (tested 12.0) and python3
set -u; cd "$(dirname "$0")/.."
NF=${1:-500}; NS=${2:-300}
RTL="rtl/*.v"
SC="single_cycle/ALU.v single_cycle/Control_Unit.v single_cycle/Data_Memory.v single_cycle/Instruction_Memory.v single_cycle/Register_File.v single_cycle/SIngle_Cycle.v"
mkdir -p build logs; ln -sfn single_cycle/Programs Programs
fail=0; filt() { grep -E '^\[TB\]'; }
python3 tools/gen_tests.py > logs/gen_tests.log || { echo "gen_tests FAILED (hand vs reference model)"; exit 1; }
iverilog -g2005 -o build/slide.vvp   tb/tb_slide.v         $RTL || exit 1
iverilog -g2005 -o build/reset.vvp   tb/tb_reset_slide.v   $RTL || exit 1
iverilog -g2005 -o build/orig.vvp    tb/tb_compare_orig.v  rtl/*.v $SC || exit 1

echo "=== directed tests (vs hand-computed values, cross-checked by the reference model) ===" | tee logs/directed.log
for t in $(cat tests/list.txt); do
  o=$(vvp build/slide.vvp +PROG=tests/$t.hex +REF=tests/$t | filt); printf "%-24s %s\n" $t "$o" | tee -a logs/directed.log
  echo "$o" | grep -q PASS || fail=1
done
echo "=== self-contained Vivado testbench (strict Verilog-2001, run from an unrelated folder, no files) ===" | tee logs/vivado_tb.log
python3 tools/gen_vivado_tb.py 60 >/dev/null
VD=$(mktemp -d); iverilog -g2001 -o $VD/v.vvp tb/vivado/tb_vivado_all.v rtl/*.v 2>&1 | grep -v timescale
o=$(cd $VD && vvp v.vvp | filt); echo "$o" | tee -a logs/vivado_tb.log; echo "$o" | grep -q "ALL .* TESTS PASSED" || fail=1
echo "=== ALU divider / modulo (5000 random + edge cases) ===" | tee logs/divider.log
iverilog -g2005 -o build/div.vvp tb/tb_alu_div.v rtl/ALU_Slide.v && { o=$(vvp build/div.vvp | filt); echo "$o" | tee -a logs/divider.log; echo "$o" | grep -q PASS || fail=1; }
echo "=== board wrapper (7-segment decode, run / pause / step / reset) ===" | tee logs/board.log
iverilog -g2005 -o build/board.vvp board/tb_board.v board/Nexys_A7_Top.v board/sim/unisim_models.v rtl/*.v 2>&1 | grep -v timescale
o=$(vvp build/board.vvp | filt); echo "$o" | tee -a logs/board.log; echo "$o" | grep -q PASS || fail=1
echo "=== reset ===" | tee logs/reset.log
o=$(vvp build/reset.vvp | filt); echo "$o" | tee -a logs/reset.log; echo "$o" | grep -q PASS || fail=1

echo "=== lock-step with the ORIGINAL single-cycle CPU (programs whose meaning is identical) ===" | tee logs/orig_compare.log
for p in 1 3 4; do
  o=$(vvp build/orig.vvp +PROG=single_cycle/Programs/Program_$p.hex | filt); printf "Program_%s  %s\n" $p "$o" | tee -a logs/orig_compare.log
  echo "$o" | grep -q PASS || fail=1
done
pass=0
for s in $(seq 1 $NS); do
  python3 tools/gen_random.py $s build/rs subset
  o=$(vvp build/orig.vvp +PROG=build/rs.hex +CYCLES=200 | filt)
  if echo "$o" | grep -q PASS; then pass=$((pass+1)); else fail=1; echo "subset seed $s: $o" | tee -a logs/orig_compare.log; fi
done
echo "random ALU/ld/st programs vs original CPU: $pass / $NS passed" | tee -a logs/orig_compare.log

echo "=== random full-ISA programs vs reference model (commit streams, final state, stalls, flushes) ===" | tee logs/random.log
pass=0
for s in $(seq 1 $NF); do
  python3 tools/gen_random.py $s build/rf full
  o=$(vvp build/slide.vvp +PROG=build/rf.hex +REF=build/rf | filt)
  if echo "$o" | grep -q PASS; then pass=$((pass+1)); echo "seed $s $o" >> logs/random.log; else fail=1; echo "seed $s $o" | tee -a logs/random.log; fi
done
echo "random full-ISA programs: $pass / $NF passed" | tee -a logs/random.log
[ $fail -eq 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
rm -f Programs; exit $fail
