#!/bin/bash
# oo.sh <syscard.pce> <cue> <outprefix> "<t:action> ..."
#   action = shot | kd:<xdotool key> | ku:<xdotool key> | rec:<seconds>
# OOTAKE_DIR = folder that holds Ootake.exe (the System Card is copied there as SYSCARD.pce)
# Needs wine (32 bit prefix), Xvfb, xdotool, ImageMagick, ffmpeg.
OOTAKE_DIR=${OOTAKE_DIR:?set OOTAKE_DIR to the folder that holds Ootake.exe}
unset MALLOC_TRIM_THRESHOLD_ MALLOC_MMAP_THRESHOLD_; mkdir -p /run/user/0; SC=$1; CUE=$2; OUT=$3; shift 3
export WINEPREFIX=${WINEPREFIX:-$OOTAKE_DIR/wineprefix} WINEARCH=win32 WINEDEBUG=${WD:--all} DISPLAY=:77 WINEDLLOVERRIDES="mscoree,mshtml="
cp "$SC" "$OOTAKE_DIR/SYSCARD.pce"
pkill -f "Xvfb :77" 2>/dev/null; sleep 0.5
Xvfb :77 -screen 0 1024x768x24 >/dev/null 2>&1 &
XP=$!
sleep 1
cd "$OOTAKE_DIR"
wine Ootake.exe "$(winepath -w "$CUE")" >"${OUT}_wine.log" 2>&1 &
for i in $(seq 1 120); do xdotool search --name "Ootake" >/dev/null 2>&1 && break; sleep 0.5; done
sleep 3
T0=$(date +%s.%N)
for a in $@; do
  t=${a%%:*}; act=${a#*:}
  now=$(date +%s.%N); sl=$(echo "$t - ($now - $T0)" | bc -l)
  if (( $(echo "$sl > 0" | bc -l) )); then sleep $sl; fi
  case $act in
    shot) import -window root "${OUT}_$t.png" 2>/dev/null;;
    key:*) xdotool key --delay 120 ${act#key:} 2>/dev/null;;
    kd:*) xdotool keydown ${act#kd:};;
    ku:*) xdotool keyup ${act#ku:};;
    rec:*) ffmpeg -v error -y -f x11grab -framerate 30 -i $DISPLAY -t ${act#rec:} -pix_fmt yuv420p "${OUT}_$t.mp4" </dev/null;;
    click:*) xy=${act#click:}; xdotool mousemove ${xy%,*} ${xy#*,} click 1;;
  esac
done
wineserver -k 2>/dev/null; kill $XP 2>/dev/null
