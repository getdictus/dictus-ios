#!/bin/bash
# gest.sh <label>: records the trackpad gestures, the caret after each, and the keyboard's trace.
U=510F768E-BC10-4BDD-8814-03B419FE9143; D=$(cd "$(dirname "$0")" && pwd)
r() { echo "$1 | $(axe describe-ui --udid $U | grep -o 'R:t [^"]*')"; }
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > $D/$1.log 2>&1 & T=$!
xcrun simctl io $U recordVideo --codec=h264 --force $D/$1.mp4 >/dev/null 2>&1 & V=$!
sleep 2
drag() { axe drag --hold 0.7 --start-x 210 --start-y 778 --end-x $((210+$2)) --end-y $((778+$3)) --duration $4 --steps $5 --post-delay 0.3 --udid $U >/dev/null; sleep 0.7; r "$1"; }
r start
drag "1 left 80, drift 8 up, fast" -80 -8 0.08 10
drag "2 straight up 45" 0 -45 0.6 60
axe tap -x 24 -y 158 --udid $U >/dev/null; sleep 0.8; r "tap: start of line 2"
drag "3 right 80 flick" 80 0 0.08 10
drag "4 left 60, down 30, slow" -60 30 0.8 80
kill -INT $V; wait $V; kill $T
echo "apple=$(grep -c 'pace=apple' $D/$1.log) hex=$(grep -c 'pace=hex' $D/$1.log)"
grep "pace=" $D/$1.log | sed 's/.*trackpad\] *//' | head -8
