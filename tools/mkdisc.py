#!/usr/bin/env python3
# Build a PC Engine CD test image (cue + track files).
# usage: mkdisc.py outdir prog.bin [--load 4000] [--exec 4000] [--ipl0 file] [--data file@sector ...]
import sys, os, struct, math, argparse
ap = argparse.ArgumentParser()
ap.add_argument('outdir'); ap.add_argument('prog')
ap.add_argument('--load', default='4000'); ap.add_argument('--exec', dest='exe', default='4000')
ap.add_argument('--ipl', default=None, help='reference 2-sector IPL image (sector0 + id strings)')
ap.add_argument('--mpr', default='0,1,2,3,4')
ap.add_argument('--open', default='0')
ap.add_argument('--raw1', default=None)
a = ap.parse_args()
os.makedirs(a.outdir, exist_ok=True)
prog = open(a.prog, 'rb').read()
nsec = (len(prog) + 2047) // 2048
prog = prog.ljust(nsec * 2048, b'\0')
sec0 = bytearray(2048); ids = bytearray(0x60)
if a.ipl:
    d = open(a.ipl, 'rb').read()
    sec0[:] = d[:2048]; ids[:] = d[2048 + 0x20: 2048 + 0x80]
else:
    s = b'PC Engine CD-ROM SYSTEM\0'
    ids[:len(s)] = s
sec1 = bytearray(2048)
load = int(a.load, 16); exe = int(a.exe, 16)
mpr = [int(x, 0) for x in a.mpr.split(',')]
sec1[0:3] = bytes([0, 0, 2]); sec1[3] = nsec
sec1[4:6] = struct.pack('<H', load); sec1[6:8] = struct.pack('<H', exe)
sec1[8:13] = bytes(mpr); sec1[13] = int(a.open, 16)
if sec1[13]:
    sec1[14:17] = bytes([0, 0, 64]); sec1[17] = 3; sec1[18:20] = struct.pack('<H', 0x1000)
    sec1[20:23] = bytes([0, 0, 80]); sec1[23] = 4; sec1[24] = 14
sec1[0x20:0x80] = ids
iso = bytearray(sec0 + sec1 + prog)
# test pattern area: sectors 64..(64+512): each sector filled with deterministic bytes
while len(iso) < 64 * 2048: iso += bytes(2048)
for s in range(64, 64 + 600):
    b = bytearray(2048)
    for i in range(2048):
        b[i] = (s * 7 + i * 13 + (i >> 8) * 31) & 0xFF
    b[0] = s & 0xFF; b[1] = s >> 8
    iso += b
while len(iso) < 3000 * 2048: iso += bytes(2048)
open(os.path.join(a.outdir, 'track02.iso'), 'wb').write(iso)
def audio(secs, freq):
    n = int(secs * 75) * 588
    out = bytearray()
    for i in range(n):
        v = int(12000 * math.sin(2 * math.pi * freq * i / 44100))
        out += struct.pack('<hh', v, -v // 2)
    return out
open(os.path.join(a.outdir, 'track01.bin'), 'wb').write(audio(4, 440))
open(os.path.join(a.outdir, 'track03.bin'), 'wb').write(audio(20, 880))
open(os.path.join(a.outdir, 'test.cue'), 'w').write(
 'FILE "track01.bin" BINARY\n  TRACK 01 AUDIO\n    INDEX 01 00:00:00\n'
 'FILE "track02.iso" BINARY\n  TRACK 02 MODE1/2048\n    PREGAP 00:03:00\n    INDEX 01 00:00:00\n'
 'FILE "track03.bin" BINARY\n  TRACK 03 AUDIO\n    PREGAP 00:02:00\n    INDEX 01 00:00:00\n')
