#!/bin/bash
# gestures.sh <udid> <outdir> <label> <space x> <space y>: the caret after each space-bar
# trackpad gesture in ProbeHost, the keyboard's trace, a video, and a capture mid-drag.
U=$1; O=$2; L=$3; X=$4; Y=$5; mkdir -p "$O"
r() { echo "$1 | $(axe describe-ui --udid $U | grep -o 'R:t [^"]*')"; }
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > "$O/$L.trace.log" 2>&1 & T=$!
xcrun simctl io $U recordVideo --codec=h264 --force "$O/$L.mp4" >/dev/null 2>&1 & V=$!
sleep 2
drag() { axe drag --hold 0.7 --start-x $X --start-y $Y --end-x $((X+$2)) --end-y $((Y+$3)) --duration $4 --steps $5 --post-delay 0.3 --udid $U >/dev/null; sleep 0.7; r "$1"; }
{
r "start"
drag "1 left 80, drift 8 up, fast" -80 -8 0.08 10
drag "2 straight up 45" 0 -45 0.6 60
axe tap -x 24 -y 158 --udid $U >/dev/null; sleep 0.8; r "tap: start of line 2"
drag "3 right 80 flick" 80 0 0.08 10
drag "4 left 60, down 30, slow" -60 30 0.8 80
( sleep 1.6; xcrun simctl io $U screenshot "$O/$L.mid-drag.png" >/dev/null 2>&1 ) & S=$!
drag "5 right 40, slow (captured mid-drag)" 40 0 3 120
wait $S
} | tee "$O/$L.carets.txt"
kill -INT $V; wait $V 2>/dev/null; sleep 0.5; kill $T
echo "moves: apple=$(grep -c 'pace=apple' "$O/$L.trace.log") hex=$(grep -c 'pace=hex' "$O/$L.trace.log")" | tee -a "$O/$L.carets.txt"
