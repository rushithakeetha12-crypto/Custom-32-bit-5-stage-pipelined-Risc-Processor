"""usage: gen_random.py <seed> <prefix> [full|subset]
full   : slide-ISA random program (cmp/beq/bgt/b/call/ret, ld/st, all ALU) -> reference files from the ISS.
subset : ALU(add sub mul and or lsl lsr asr, imm div/mod) + mov imm + ld/st only -> programs whose meaning is the
         same in the ORIGINAL single-cycle RTL, used for lock-step comparison with it (no reference files needed)."""
import sys, os, random
sys.path.insert(0, os.path.dirname(__file__))
from simplerisc import *
seed = int(sys.argv[1]); prefix = sys.argv[2]; mode = sys.argv[3] if len(sys.argv) > 3 else 'full'

def build(rnd, n):
    recent = []
    def D():                                                                      # destinations (remembered)
        d = rnd.choice([1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5, 6, 0, 7]); recent.append(d); return d
    def S():                                                                      # sources, biased to recent writers
        x = rnd.random()
        if recent and x < 0.40: return recent[-1]
        if len(recent) > 1 and x < 0.60: return recent[-2]
        return rnd.choice([1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5, 6, 0, 7, 15])
    p = [mov_i(i, rnd.randint(0, 3)) for i in range(1, 7)]
    while len(p) < n + 6:
        k = rnd.random(); pos = len(p)
        if mode == 'subset':
            if k < 0.40: p.append(rr(rnd.choice(['add', 'sub', 'mul', 'and_', 'or_', 'lsl', 'lsr', 'asr']), D(), S(), S()))
            elif k < 0.60:
                op = rnd.choice(['add', 'sub', 'mul', 'and_', 'or_', 'lsl', 'lsr', 'asr', 'div', 'mod'])
                p.append(ri(op, D(), S(), rnd.randint(1, 9) if op in ('div', 'mod') else rnd.randint(-8, 40)))
            elif k < 0.68: p.append(mov_i(D(), rnd.randint(-4, 12)))
            elif k < 0.82: p.append(ld(D(), S(), rnd.randint(0, 60)))
            elif k < 0.96: p.append(st(S(), S(), rnd.randint(0, 60)))
            else: p.append(nop())
            continue
        if k < 0.20: p.append(rr(rnd.choice(['add', 'sub', 'mul', 'and_', 'or_', 'lsl', 'lsr', 'asr']), D(), S(), S()))
        elif k < 0.32:
            op = rnd.choice(['add', 'sub', 'mul', 'and_', 'or_', 'lsl', 'lsr', 'asr', 'div', 'mod'])
            p.append(ri(op, D(), S(), rnd.randint(1, 9) if op in ('div', 'mod') else rnd.randint(-8, 40)))
        elif k < 0.36: p.append(not_r(D(), S()))
        elif k < 0.39: p.append(not_i(D(), rnd.randint(-4, 9)))
        elif k < 0.43: p.append(mov_r(D(), S()))
        elif k < 0.47: p.append(mov_i(D(), rnd.randint(-4, 12)))
        elif k < 0.58: p.append(cmp_r(S(), S()) if rnd.random() < 0.6 else cmp_i(S(), rnd.randint(-3, 6)))
        elif k < 0.67: p.append(ld(D(), S(), rnd.randint(0, 60)))
        elif k < 0.75: p.append(st(S(), S(), rnd.randint(0, 60)))
        elif k < 0.85:
            off = rnd.randint(1, 4) if rnd.random() < 0.93 else -rnd.randint(2, 4)
            p.append(rnd.choice([beq, bgt])(off))
        elif k < 0.88: p.append(b(rnd.randint(1, 3)))
        elif k < 0.91: p.append(call(rnd.randint(1, 3)))
        elif k < 0.97:                                                    # mov r15,<fwd addr> ; 0-2 fillers ; ret
            nf = rnd.randint(0, 2)
            p.append(mov_i(15, 4 * (pos + 2 + nf + rnd.randint(0, 3))))
            for _ in range(nf): p.append(rr('add', D(), S(), S()) if rnd.random() < 0.5 else nop())
            p.append(ret())
        elif k < 0.985: p.append(ld(15, S(), rnd.randint(0, 60)))
        else: p.append(nop())
    return p

for attempt in range(200):
    rnd = random.Random(seed * 1000 + attempt)
    prog = build(rnd, 36)
    if mode == 'subset': break
    iss = ISS(prog).run()
    if iss.valid and iss.n_exec <= 160 and iss.pc < 4 * len(prog) + 64: break
else: sys.exit('no terminating program for seed %d' % seed)
write_hex(prefix + '.hex', prog)
if mode == 'full': write_ref(prefix, iss)
