#!/bin/zsh
# seq.sh: switch on, keyboard up: cover, unfold, turn, turn back, fold (video 3, the #1160 case).
# One display records at a time, so the sequence is three clips cut at the moments the panel changes.
S=${0:h:h}; U=$(cat $S/udid); C=$S/out/seq; mkdir -p $C
P=$(cat $S/group)/Library/Preferences/group.solutions.pivi.dictus
for k in dictus.keyboard.duoKeyPlane dictus.keyboard.duoGridHeights; do xcrun simctl spawn $U defaults write $P $k -bool YES; done
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
start() { xcrun simctl io $U recordVideo --display=$2 --codec=h264 --force $C/$1.mp4 >/dev/null 2>&1 & RP=$!; sleep 1.5; }
stop() { kill -INT $RP; wait $RP 2>/dev/null; }
H rotate portrait; H angle 0; sleep 4
xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1
xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8
start s1-plie 1;        sleep 2; H ramp 0 180 1200; sleep 2.5; stop
start s2-ouvert 3;      sleep 2.5; H rotate landscape-left; sleep 4; H rotate portrait; sleep 4; stop
start s3-replie 1;      H ramp 180 0 1200; sleep 4.5; stop
