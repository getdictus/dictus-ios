#!/bin/zsh
# shot.sh <udid> <out.png> [display]: fresh keyboard in KbProbe, then a screenshot.
U=$1; OUT=$2; DISP=${3:-}
xcrun simctl terminate $U study.kbprobe 2>/dev/null
pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid
sleep 1
xcrun simctl launch $U study.kbprobe ${=PROBE_ARGS:-} >/dev/null
sleep 7
if [ -n "$DISP" ]; then xcrun simctl io $U screenshot --display=$DISP $OUT >/dev/null 2>&1; else xcrun simctl io $U screenshot $OUT >/dev/null 2>&1; fi
echo "$OUT"
