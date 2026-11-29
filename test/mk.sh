#!/bin/bash
# mk.sh <name> : build test/<name>.s into ../build/d_<name>/test.cue
# Set IPL=/path/to/ipl-scd.dat (2 sectors) when the disc must also boot on an original System Card.
set -e
cd "$(dirname "$0")"
mkdir -p ../build
ca65 $EXTRA $1.s -o ../build/$1.o -l ../build/$1.lst
ld65 -C prg.cfg ../build/$1.o -o ../build/$1.bin
python3 ../tools/mkdisc.py ../build/d_$1 ../build/$1.bin ${IPL:+--ipl "$IPL"}
