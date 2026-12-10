#!/bin/bash
# swipe-shot.sh <udid> <outprefix> <delay> <points...> — draws a stroke and screenshots mid-stroke.
U=$1; OUT=$2; DELAY=$3; shift 3
AXE=$(dirname "$0")/axe/axe
"$AXE" draw "$@" --duration 2.0 --udid "$U" >/dev/null 2>&1 &
sleep "$DELAY"
xcrun simctl io "$U" screenshot "$OUT-a.png" >/dev/null 2>&1
sleep 0.25
xcrun simctl io "$U" screenshot "$OUT-b.png" >/dev/null 2>&1
wait
