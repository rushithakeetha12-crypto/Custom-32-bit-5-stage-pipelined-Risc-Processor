"""Directed tests for the slide ISA. Expected values are HAND-COMPUTED here and cross-checked against the
independent ISS (script fails if they disagree); the ISS then writes the reference files."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from simplerisc import *
OUT = os.path.join(os.path.dirname(__file__), '..', 'tests'); os.makedirs(OUT, exist_ok=True)
tests = []
def T(name, desc, pc, regs, mem=None, stalls=0, flushes=0, E=0, GT=0): tests.append((name, desc, pc, regs, mem or {}, stalls, flushes, E, GT))
N = (nop(), 'nop'); pad = lambda n=3: [N] * n

T('t01_alu_reg', 'register-format ALU: add sub mul div mod and or not mov lsl lsr asr, cmp (hazard-free)',
  [(mov_i(1, 100), 'mov r1,100'), (mov_i(2, 7), 'mov r2,7'), *pad(),
   (rr('add', 3, 1, 2), 'add r3,r1,r2'), (rr('sub', 4, 1, 2), 'sub r4'), (rr('mul', 5, 1, 2), 'mul r5'),
   (rr('div', 6, 1, 2), 'div r6'), (rr('mod', 7, 1, 2), 'mod r7'), (rr('and_', 8, 1, 2), 'and r8'),
   (rr('or_', 9, 1, 2), 'or r9'), (not_r(10, 2), 'not r10,r2'), (mov_r(11, 2), 'mov r11,r2'),
   (rr('lsl', 12, 2, 2), 'lsl r12,r2,r2'), (rr('lsr', 13, 1, 2), 'lsr r13'), (rr('asr', 14, 1, 2), 'asr r14'),
   (cmp_r(1, 2), 'cmp r1,r2 (E=0,GT=1)')],
  {1: 100, 2: 7, 3: 107, 4: 93, 5: 700, 6: 14, 7: 2, 8: 4, 9: 103, 10: 0xFFFFFFF8, 11: 7, 12: 896, 13: 0, 14: 0}, GT=1)

T('t02_alu_imm', 'immediate-format ALU incl. negative immediates, not/mov imm, cmp imm',
  [(mov_i(1, 40), 'mov r1,40'), (mov_i(2, -5), 'mov r2,-5'), *pad(),
   (ri('add', 3, 1, 2), 'add r3,r1,#2'), (ri('sub', 4, 1, 50), 'sub r4,r1,#50'), (ri('mul', 5, 1, -2), 'mul r5,r1,#-2'),
   (ri('div', 6, 1, 6), 'div r6'), (ri('mod', 7, 1, 6), 'mod r7'), (ri('and_', 8, 1, 15), 'and r8'),
   (ri('or_', 9, 1, 15), 'or r9'), (ri('lsl', 10, 1, 3), 'lsl r10'), (ri('lsr', 11, 2, 28), 'lsr r11,r2,#28'),
   (ri('asr', 12, 2, 28), 'asr r12,r2,#28'), (not_i(13, 5), 'not r13,#5'), (mov_i(14, -1), 'mov r14,#-1'),
   (cmp_i(1, 40), 'cmp r1,#40 (E=1)')],
  {1: 40, 2: 0xFFFFFFFB, 3: 42, 4: (-10) & M32, 5: (-80) & M32, 6: 6, 7: 4, 8: 8, 9: 47, 10: 320, 11: 0xF,
   12: M32, 13: 0xFFFFFFFA, 14: M32}, E=1)

T('t03_raw_forwarding', 'RAW at distance 1/2/3, both operands, youngest producer wins, op2 forwarding for mov/not',
  [(mov_i(1, 5), 'mov r1,5'), (rr('add', 2, 1, 1), 'd1 both ops = 10'), (rr('add', 3, 2, 1), 'r2 d1, r1 d2 = 15'),
   (rr('sub', 4, 3, 2), '= 5'), (mov_i(5, 1), ''), (mov_i(5, 2), 'younger write'), (rr('add', 6, 5, 5), '= 4'),
   (mov_i(7, 9), ''), N, N, (rr('add', 8, 7, 7), 'd3 RF bypass = 18'), (rr('add', 9, 8, 8), '36'),
   (rr('add', 9, 9, 9), '72'), (rr('add', 9, 9, 9), '144'), (mov_r(10, 9), 'mov r10,r9 (op2 fwd) = 144'),
   (not_r(11, 10), 'not r11,r10 (op2 fwd)')],
  {1: 5, 2: 10, 3: 15, 4: 5, 5: 2, 6: 4, 7: 9, 8: 18, 9: 144, 10: 144, 11: (~144) & M32})

T('t04_load_store', 'ld/st, load-use stalls (ALU operand, store data, load address)',
  [(mov_i(1, 77), ''), (mov_i(2, 0), ''), (st(1, 2, 0), 'st r1,0[r2] (data fwd)'), (ld(3, 2, 0), 'ld r3,0[r2]'),
   (rr('add', 4, 3, 3), 'load-use stall -> 154'), (ld(5, 2, 0), ''), N, (rr('add', 6, 5, 1), 'd2 no stall'),
   (ri('add', 7, 2, 8), 'r7=8'), (st(4, 7, 4), 'st r4,4[r7] -> mem[3]'), (ld(8, 7, 4), 'ld r8,4[r7]'),
   (st(8, 2, 16), 'st r8,16[r2]: store-data load-use stall -> mem[4]'), (mov_i(9, 4), ''), (ld(10, 9, 0), 'ld r10 = mem[1] = 0'),
   (st(1, 9, 0), 'st r1,0[r9] -> mem[1]'), (ld(11, 9, 0), '= 77'), (ld(12, 11, 0), 'ld r12,0[r11]: load->address stall'),
   (st(11, 2, 40), 'st r11,40[r2] -> mem[10]')],
  {1: 77, 2: 0, 3: 77, 4: 154, 5: 77, 6: 154, 7: 8, 8: 154, 9: 4, 10: 0, 11: 77, 12: 0},
  {0: 77, 1: 77, 3: 154, 4: 154, 10: 77}, stalls=3)

T('t05_cmp_branches', 'cmp + beq/bgt taken & not taken, wrong-path mov/st squashed, forwarded cmp operand',
  [(mov_i(1, 3), ''), (mov_i(2, 3), ''), (mov_i(3, 5), ''),                           # 0-2
   (cmp_r(1, 2), 'E=1'), (beq(3), 'beq +3 -> 7 taken'),                                # 3,4
   (mov_i(9, 99), 'WRONG PATH'), (st(3, 0, 8), 'WRONG PATH st'),                       # 5,6
   (mov_i(4, 1), 'target'), (cmp_r(1, 3), 'E=0 GT=0'), (beq(3), 'not taken'),          # 7,8,9
   (mov_i(5, 2), ''), (mov_i(6, 3), ''),                                               # 10,11
   (cmp_r(3, 1), 'GT=1'), (bgt(3), 'bgt +3 -> 16 taken'),                              # 12,13
   (mov_i(9, 98), 'WRONG PATH'), (mov_i(10, 98), 'WRONG PATH'),                        # 14,15
   (cmp_r(1, 3), 'GT=0'), (bgt(3), 'not taken'), (mov_i(7, 7), ''), (mov_i(8, 8), ''), # 16-19
   (ri('add', 11, 1, 4), 'r11=7'), (cmp_r(11, 7), 'cmp with d1-forwarded r11: E=1'),   # 20,21
   (beq(3), 'beq +3 -> 25 taken'), (mov_i(12, 111), 'WRONG PATH'), (mov_i(13, 111), 'WRONG PATH'), # 22-24
   (mov_i(14, 14), 'target')],                                                         # 25
  {1: 3, 2: 3, 3: 5, 4: 1, 5: 2, 6: 3, 7: 7, 8: 8, 11: 7, 14: 14}, flushes=3, E=1, GT=0)

T('t06_jump_loop', 'b forward/backward, cmp+bgt loop (flags consumed the cycle after cmp)',
  [(mov_i(1, 5), 'counter'), (mov_i(2, 0), 'sum'), (b(3), 'b +3 -> 5'), (mov_i(9, 1), 'WRONG'), (mov_i(9, 2), 'WRONG'),   # 0-4
   (rr('add', 2, 2, 1), 'loop'), (ri('sub', 1, 1, 1), ''), (cmp_r(1, 0), 'r1 vs r0'), (bgt(-3), 'bgt -3 -> 5'),          # 5-8
   (mov_i(3, 42), ''), (b(2), 'b +2 -> 12'), (mov_i(9, 3), 'WRONG'), (mov_i(4, 44), '')],                                # 9-12
  {1: 0, 2: 15, 3: 42, 4: 44}, flushes=6, E=1, GT=0)

T('t07_call_ret', 'call/ret, link forwarding & bypass into ret, ret fed by mov r15 (forwarded), squashed-then-executed instrs',
  [(mov_i(1, 1), ''), (call(5), 'call +5 -> 6, r15=8'), (ri('add', 3, 2, 1), 'runs after return'),     # 0-2
   (b(5), 'b +5 -> 8'), (mov_i(9, 1), 'never'), (mov_i(9, 2), 'never'),                                # 3-5
   (ri('add', 2, 1, 10), 'function: r2=11'), (ret(), 'ret -> r15 (=8)'),                               # 6,7
   (mov_i(4, 4), ''), (mov_i(15, 52), 'r15 = idx 13'), (ret(), 'ret fed by mov r15 (EX/MEM fwd)'),      # 8-10
   (mov_i(6, 66), 'skipped'), (mov_i(6, 67), 'skipped'), (mov_i(5, 5), 'ret target'),                   # 11-13
   (call(3), 'call +3 -> 17, r15=60'), (mov_i(7, 7), 'after return'), (b(3), 'b +3 -> 19'),             # 14-16
   (ret(), 'ret straight after call (RF bypass of link)'), (mov_i(10, 1), 'never'), (mov_i(8, 8), '')],# 17-19
  {1: 1, 2: 11, 3: 12, 4: 4, 5: 5, 7: 7, 8: 8, 15: 60}, flushes=7)

f = {1: 1, 2: 1}; p = [(mov_i(1, 1), ''), (mov_i(2, 1), '')]
for rd_, x, y in [(3, 1, 2), (4, 2, 3), (5, 3, 4), (6, 4, 5), (7, 5, 6), (8, 6, 7), (9, 7, 8), (10, 8, 9), (11, 9, 10), (12, 10, 11)]:
    p.append((rr('add', rd_, x, y), 'fib')); f[rd_] = f[x] + f[y]
T('t08_dependent_chain', 'back-to-back dependent instructions (fibonacci)', p, f)

T('t09_div_by_zero', 'div/mod by zero return 0 (no latch)',
  [(mov_i(1, 9), ''), (mov_i(2, 0), ''), *pad(), (rr('div', 3, 1, 2), ''), (rr('mod', 4, 1, 2), ''), (mov_i(5, 55), '')],
  {1: 9, 2: 0, 3: 0, 4: 0, 5: 55})

T('t10_flags_persist', 'flags persist across ALU ops; cmp imm; branches use the last cmp',
  [(mov_i(1, 10), ''), (cmp_i(1, 10), 'E=1'), (ri('add', 2, 1, 1), 'flags unchanged'), (ri('sub', 3, 2, 5), ''),
   (beq(3), 'beq +3 -> 7 (taken, old flags)'), (mov_i(9, 1), 'WRONG'), (mov_i(9, 2), 'WRONG'),
   (cmp_i(1, 3), 'GT=1 E=0'), (mov_i(4, 4), ''), (beq(3), 'not taken'), (bgt(3), 'bgt -> 13 taken'),
   (mov_i(9, 3), 'WRONG'), (mov_i(9, 4), 'WRONG'), (mov_i(5, 5), ''), (cmp_i(5, -1), 'signed: 5 > -1'),
   (bgt(2), 'bgt +2 -> 17'), (mov_i(9, 5), 'WRONG'), (mov_i(6, 6), '')],
  {1: 10, 2: 11, 3: 6, 4: 4, 5: 5, 6: 6}, flushes=3, E=0, GT=1)

T('t11_load_branch_hazards', 'load -> cmp, load -> ret (stalls) with branch redirect',
  [(mov_i(1, 20), ''), (mov_i(2, 0), ''), (st(1, 2, 0), 'mem[0]=20'), (ld(3, 2, 0), ''),
   (cmp_r(3, 1), 'load-use stall; E=1'), (beq(3), 'beq +3 -> 8'), (mov_i(9, 1), 'WRONG'), (mov_i(9, 2), 'WRONG'),
   (mov_i(4, 52), 'target idx 13'), (st(4, 2, 8), 'mem[2]=52 (store-data fwd)'), (ld(15, 2, 8), 'ld r15'),
   (ret(), 'load-use stall into ret'), (mov_i(9, 3), 'skipped'), (mov_i(5, 5), '')],
  {1: 20, 2: 0, 3: 20, 4: 52, 5: 5, 15: 52}, {0: 20, 2: 52}, stalls=2, flushes=2, E=1, GT=0)

ok = True
for name, desc, pc, regs, mem, stalls, flushes, E, GT in tests:
    prog = [w for w, _ in pc]; com = [c for _, c in pc]
    iss = ISS(prog).run()
    er = [0] * 16
    for k, v in regs.items(): er[k] = v & M32
    em = [0] * 256
    for k, v in mem.items(): em[k] = v & M32
    bad = [(k, hex(iss.r[k]), hex(er[k])) for k in range(16) if iss.r[k] != er[k]]
    badm = [(k, hex(iss.m[k]), hex(em[k])) for k in range(256) if iss.m[k] != em[k]]
    if bad or badm or not iss.valid or (iss.stalls, iss.flushes, iss.E, iss.GT) != (stalls, flushes, E, GT):
        ok = False; print('HAND-vs-ISS MISMATCH', name, bad, badm[:4], 'stalls/flushes/E/GT iss', (iss.stalls, iss.flushes, iss.E, iss.GT), 'hand', (stalls, flushes, E, GT), 'valid', iss.valid)
    write_hex(os.path.join(OUT, name + '.hex'), prog, com); write_ref(os.path.join(OUT, name), iss)
    print('%-24s %2d instr stalls=%d flushes=%d  %s' % (name, len(prog), iss.stalls, iss.flushes, desc))
open(os.path.join(OUT, 'list.txt'), 'w').write('\n'.join(t[0] for t in tests) + '\n')
sys.exit(0 if ok else 1)
