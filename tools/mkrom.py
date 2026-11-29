#!/usr/bin/env python3
# assemble the final 256KB ROM image:  code banks 0-1, font banks, ID string
import sys
code, fdir, out = sys.argv[1:4]
rom = bytearray(b'\xff' * 0x40000)
c = open(code, 'rb').read(); assert len(c) == 0x4000, len(c)
rom[0:0x4000] = c
f16 = open(fdir + '/font16.bin', 'rb').read(); f12 = open(fdir + '/font12.bin', 'rb').read()
rom[2 * 0x2000: 2 * 0x2000 + len(f16)] = f16; assert len(f16) <= 15 * 0x2000
rom[17 * 0x2000: 17 * 0x2000 + len(f12)] = f12; assert len(f12) <= 9 * 0x2000
psg = open(code.replace('code.bin', 'psg.bin'), 'rb').read(); assert len(psg) == 0x2000
rom[26 * 0x2000: 27 * 0x2000] = psg
ident = b'PC Engine CD-ROM SYSTEM\0'
rom[0x3FFB6: 0x3FFB6 + len(ident)] = ident
open(out, 'wb').write(rom)
print('rom ok', out)
