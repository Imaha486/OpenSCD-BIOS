#!/bin/bash
# Build build/openscd.pce and check it against the released image.
# Needs cc65 (ca65/ld65, tested with 2.19) and python3.  The build is
# deterministic: the same sources always give the same 262,144 bytes.
set -e
cd "$(dirname "$0")"
mkdir -p build
( cd src
  python3 ../tools/mkpsg.py psgtbl.inc
  ca65 -g psg.s -o ../build/psg.o -l ../build/psg.lst
  ld65 -C psg.cfg ../build/psg.o -o ../build/psg.bin -m ../build/psg.map
  ca65 -g bios.s -o ../build/bios.o -l ../build/bios.lst
  ca65 -g boot.s -o ../build/boot.o -l ../build/boot.lst
  ld65 -C rom.cfg ../build/bios.o ../build/boot.o -o ../build/code.bin -m ../build/code.map -Ln ../build/code.lbl )
python3 tools/mkrom.py build/code.bin src/font build/openscd.pce
python3 - <<'PY'
import hashlib
h = hashlib.sha1(open('build/openscd.pce', 'rb').read()).hexdigest()
want = open('openscd.pce.sha1').read().split()[0]
print('build/openscd.pce  SHA-1', h)
print('same as the released openscd.pce' if h == want else 'DIFFERENT from the released openscd.pce (' + want + ')')
PY
