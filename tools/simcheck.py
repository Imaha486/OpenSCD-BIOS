#!/usr/bin/env python3
# Report byte sequences shared between a built ROM and a reference ROM
# (used to make sure the replacement contains nothing from the original).
import sys
ref = open(sys.argv[1], 'rb').read(); m = open(sys.argv[2], 'rb').read()
k = int(sys.argv[3]) if len(sys.argv) > 3 else 12
lbl = []
if len(sys.argv) > 4:
    for l in open(sys.argv[4]):
        p = l.split(); n = p[2][1:]
        if not n.startswith('@') and not n.startswith('__'): lbl.append((int(p[1], 16), n))
    lbl.sort()
def sym(a):
    b = None
    for x, n in lbl:
        if x <= a: b = (x, n)
    return '%s+%d' % (b[1], a - b[0]) if b else ''
og = set(ref[i:i + k] for i in range(len(ref) - k))
hits = [i for i in range(0, 0x4000 - k) if m[i:i + k] in og and len(set(m[i:i + k])) > 3]
runs = []
for i in hits:
    if runs and i <= runs[-1][1] + 1: runs[-1][1] = i
    else: runs.append([i, i])
tot = 0
for a, b in runs:
    L = b - a + k; tot += L
    addr = 0xE000 + a if a < 0x2000 else 0xC000 + a - 0x2000
    print('%04X len %3d %-20s %s' % (addr, L, sym(addr), m[a:a + min(L, 28)].hex()))
print('code banks: %d bytes in %d shared runs of %d+ bytes' % (tot, len(runs), k))
