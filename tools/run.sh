#!/bin/bash
# run.sh <bios.pce> <cue> <outprefix> [frames] [keys]
# Runs MAME (pce + CD) with tools/run.lua and writes <outprefix>.* (RAM dumps, logs, snapshots).
# MAME=/path/to/mame overrides the emulator binary.
B=$1; C=$2; O=$3; export T_OUT=$O T_FRAMES=${4:-900}; export T_KEYS="${5:-200:P1 Run,300:P1 Run,400:P1 Run}"
HERE=$(cd "$(dirname "$0")" && pwd)
D=$(dirname $O); mkdir -p $D/snap_$(basename $O); find $D/snap_$(basename $O) -name "*.png" -delete
cd $D && timeout 300 ${MAME:-mame} pce -cart $B -cdrom $C $T_DBG -video none -sound none -nothrottle -skip_gameinfo \
  -snapshot_directory $D/snap_$(basename $O) -nvram_directory $D/nv_$(basename $O) -cfg_directory $D/cfg -autoboot_script $HERE/run.lua 2>&1 | grep -v "^$" | tail -${T_TAIL:-5}
