#!/bin/bash
# bent.sh <udid> <outdir>: one finger holds the space bar, goes 60 pt left, then 22 pt straight
# up with no rest, and lifts (iPhone 17). The caret before and after, the trace, a video.
U=$1; O=$2
r() { echo "$1 | $(axe describe-ui --udid $U | grep -o 'R:t [^"]*')"; }
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > "$O/on.trace.log" 2>&1 & T=$!
xcrun simctl io $U recordVideo --codec=h264 --force "$O/on.mp4" >/dev/null 2>&1 & V=$!
sleep 2
{ r "start"
axe batch --udid $U --step "touch -x 210 -y 791 --down" --step "sleep 0.7" --step "draw 210,791 150,791 150,769 --duration 0.3" >/dev/null; sleep 1
r "60 pt left, then 22 pt up"; } | tee "$O/on.carets.txt"
kill -INT $V; wait $V 2>/dev/null; kill $T
