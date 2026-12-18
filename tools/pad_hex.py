"""usage: pad_hex.py in.hex out.hex   - strips // comments and pads the program to 256 words with nop (0x68000000)."""
import sys
w = [l.split('//')[0].strip() for l in open(sys.argv[1])]
w = [x for x in w if x]
assert len(w) <= 256, "program longer than the 256-word instruction memory"
open(sys.argv[2], 'w').write('\n'.join(w + ['68000000'] * (256 - len(w))) + '\n')
