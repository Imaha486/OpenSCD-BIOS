#!/usr/bin/env python3
# Build font data for the BIOS from the public-domain Shinonome bitmap fonts.
#  out/font16.bin : JIS rows 1-8,16-47 (3760 glyphs) 16x16, 32 bytes each
#  out/font12.bin : same glyph set 12x12, packed 18 bytes each (12 bits per row, MSB first)
#  out/ascii8x16.bin : $20-$7F, 16 bytes each
import sys, subprocess, gzip, os
D = '/usr/share/fonts/X11/misc/'
def bdf(name):
    raw = gzip.open(D + name).read()
    open(out + '/_f.pcf', 'wb').write(raw)
    txt = subprocess.run(['pcf2bdf', out + '/_f.pcf'], capture_output=True).stdout.decode('latin-1')
    glyphs = {}; fbb = None
    lines = txt.split('\n'); i = 0
    while i < len(lines):
        l = lines[i]
        if l.startswith('FONTBOUNDINGBOX'):
            fbb = [int(x) for x in l.split()[1:]]
        if l.startswith('ENCODING'):
            enc = int(l.split()[1]); bbx = None
            while not lines[i].startswith('BITMAP'):
                if lines[i].startswith('BBX'): bbx = [int(x) for x in lines[i].split()[1:]]
                i += 1
            i += 1; rows = []
            while not lines[i].startswith('ENDCHAR'):
                rows.append(lines[i].strip()); i += 1
            W, H, XO, YO = fbb
            bw, bh, bx, by = bbx
            g = [0] * H
            top = (H + YO) - (bh + by)       # rows above glyph
            for r, hx in enumerate(rows):
                v = int(hx, 16) << (32 - len(hx) * 4)  # left aligned 32 bit
                v >>= (bx - XO)
                if 0 <= top + r < H: g[top + r] = (v >> (32 - W)) & ((1 << W) - 1)
            glyphs[enc] = g
        i += 1
    return glyphs, fbb
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
rows = list(range(1, 9)) + list(range(16, 48))
k16, f = bdf('shnmk16.pcf.gz'); assert f[0] == 16 and f[1] == 16, f
k12, f = bdf('shnmk12.pcf.gz'); assert f[0] == 12 and f[1] == 12, f
b16 = bytearray(); b12 = bytearray(); n = 0
for r in rows:
    for c in range(1, 95):
        code = ((r + 0x20) << 8) | (c + 0x20)
        g = k16.get(code, [0] * 16)
        for v in g: b16 += bytes([v >> 8, v & 255])
        g = k12.get(code, [0] * 12)
        bits = 0
        for v in g: bits = (bits << 12) | v
        b12 += bits.to_bytes(18, 'big'); n += 1
open(out + '/font16.bin', 'wb').write(b16); open(out + '/font12.bin', 'wb').write(b12)
a, f = bdf('shnm8x16r.pcf.gz'); assert f[0] == 8, f
ba = bytearray()
for ch in range(0x20, 0x80):
    g = a.get(ch, [0] * 16); ba += bytes(g[:16])
open(out + '/ascii8x16.bin', 'wb').write(ba)
print('glyphs', n, len(b16), len(b12), len(ba), 'missing16', sum(1 for r in rows for c in range(1,95) if (((r+0x20)<<8)|(c+0x20)) not in k16))
os.remove(out + '/_f.pcf')
