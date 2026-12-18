"""SimpleRISC (slide ISA) assembler helpers + independent reference model (ISS).
Encoding (slide): branch  : op[31:27] offset[26:0]
                  register: op[31:27] I[26] rd[25:22] rs1[21:18] rs2[17:14]
                  immediate: op[31:27] I[26] rd[25:22] rs1[21:18] imm[17:0]
Semantics (see docs/DATAPATH.md for the assumptions): cmp sets Flags.E/Flags.GT; beq/bgt test the flags;
branchTarget = pc + (offset27 << SHIFT); call: r15 = pc+4; ret: pc = r15; not rd,op2 : rd = ~op2;
mov rd,op2; ld/st address = rs1 + imm; st stores regs[rd]; div/mod unsigned, by zero -> 0."""
M32 = 0xFFFFFFFF
SHIFT = 2
OP = dict(add=0, sub=1, mul=2, div=3, mod=4, cmp=5, and_=6, or_=7, not_=8, mov=9, lsl=10, lsr=11,
          asr=12, nop=13, ld=14, st=15, beq=16, bgt=17, b=18, call=19, ret=20)
NOP = 0x68000000
def rr(op, rd, rs1, rs2): return (OP[op] << 27) | (rd << 22) | (rs1 << 18) | (rs2 << 14)
def ri(op, rd, rs1, imm): return (OP[op] << 27) | (1 << 26) | (rd << 22) | (rs1 << 18) | (imm & 0x3FFFF)
def mov_i(rd, imm): return ri('mov', rd, 0, imm)
def mov_r(rd, rs2): return rr('mov', rd, 0, rs2)
def not_r(rd, rs2): return rr('not_', rd, 0, rs2)
def not_i(rd, imm): return ri('not_', rd, 0, imm)
def cmp_r(rs1, rs2): return rr('cmp', 0, rs1, rs2)
def cmp_i(rs1, imm): return ri('cmp', 0, rs1, imm)
def ld(rd, rs1, imm): return ri('ld', rd, rs1, imm)
def st(rd, rs1, imm): return ri('st', rd, rs1, imm)        # st rd, imm[rs1]  (mem = regs[rd])
def _br(op, off_words): return (OP[op] << 27) | (off_words & 0x7FFFFFF)
def beq(off): return _br('beq', off)
def bgt(off): return _br('bgt', off)
def b(off): return _br('b', off)
def call(off): return _br('call', off)
def ret(): return OP['ret'] << 27
def nop(): return NOP
def s32(x): x &= M32; return x - (1 << 32) if x & 0x80000000 else x
def sx(x, n): x &= (1 << n) - 1; return x - (1 << n) if x >> (n - 1) else x

class ISS:
    def __init__(self, prog):
        self.n = len(prog); self.imem = [NOP] * 256
        for i, w in enumerate(prog): self.imem[i] = w
        self.r = [0] * 16; self.m = [0] * 256; self.pc = 0; self.E = 0; self.GT = 0
        self.n_exec = self.stalls = self.flushes = 0; self.prev_ld = None
        self.rtr = []; self.mtr = []; self.valid = True

    def step(self):
        w = self.imem[(self.pc >> 2) & 0xFF]; pc = self.pc
        op = (w >> 27) & 31; I = (w >> 26) & 1; rd = (w >> 22) & 15; rs1 = (w >> 18) & 15; rs2 = (w >> 14) & 15
        imm = sx(w, 18) & M32; off = sx(w, 27)
        grp = op <= 12
        op1a = 15 if op == 20 else rs1; op2a = rd if op == 15 else rs2
        u1 = (grp and op not in (8, 9)) or op in (14, 15, 20); u2 = (grp and not I) or op == 15
        used = ([op1a] if u1 else []) + ([op2a] if u2 else [])
        if self.prev_ld is not None and self.prev_ld in used: self.stalls += 1
        self.prev_ld = rd if op == 14 else None
        self.n_exec += 1
        A = self.r[op1a]; o2 = self.r[op2a]
        B = imm if (I if grp else op in (14, 15)) else o2
        nxt = (pc + 4) & M32
        def wr(d, v): self.r[d] = v & M32; self.rtr.append((d << 32) | (v & M32))
        if grp:
            if op == 5: self.E = int(A == B); self.GT = int(s32(A) > s32(B))
            else:
                res = {0: lambda: A + B, 1: lambda: A - B, 2: lambda: A * B, 3: lambda: A // B if B else 0,
                       4: lambda: A % B if B else 0, 6: lambda: A & B, 7: lambda: A | B, 8: lambda: ~B, 9: lambda: B,
                       10: lambda: A << (B & 31), 11: lambda: A >> (B & 31), 12: lambda: s32(A) >> (B & 31)}[op]()
                wr(rd, res)
        elif op == 14: wr(rd, self.m[((A + B) >> 2) & 0xFF])
        elif op == 15:
            i = ((A + B) >> 2) & 0xFF; self.m[i] = o2; self.mtr.append((i << 32) | o2)
        elif op in (16, 17, 18, 19, 20):
            tgt = (pc + (off << SHIFT)) & M32
            taken = op in (18, 19, 20) or (op == 16 and self.E) or (op == 17 and self.GT)
            if op == 19: wr(15, pc + 4)
            if taken: nxt = A if op == 20 else tgt; self.flushes += 1
        self.pc = nxt

    def run(self, cap=600):
        for _ in range(cap):
            if self.pc >= 4 * self.n and self.pc < 1024: return self
            if self.pc >= 1024: self.valid = False; return self
            self.step()
        self.valid = False; return self
    def cycles(self): return self.n_exec + 4 + self.stalls + 2 * self.flushes + 8

def write_hex(path, prog, comments=None):
    with open(path, 'w') as f:
        for i, w in enumerate(prog): f.write('%08X' % w + ((' // ' + comments[i]) if comments and comments[i] else '') + '\n')

def write_ref(prefix, iss, stalls=None, flushes=None):
    """<prefix>.exp : 16 regs, 256 mem words, flagE, flagGT ; .meta : stalls, flushes, cycles ; .rtr/.mtr commit traces"""
    with open(prefix + '.exp', 'w') as f:
        for v in iss.r + iss.m + [iss.E, iss.GT]: f.write('%08x\n' % v)
    with open(prefix + '.meta', 'w') as f:
        f.write('%x\n%x\n%x\n' % (iss.stalls, iss.flushes, iss.cycles()))
    for ext, tr in (('.rtr', iss.rtr), ('.mtr', iss.mtr)):
        with open(prefix + ext, 'w') as f:
            f.write('%010x\n' % len(tr))
            for e in tr: f.write('%010x\n' % e)
