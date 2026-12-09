#!/bin/zsh
# clips.sh: switch on, one short clip per posture, letters then 123 (video 2).
S=${0:h:h}; U=$(cat $S/udid); C=$S/out/clips; mkdir -p $C
P=$(cat $S/group)/Library/Preferences/group.solutions.pivi.dictus
for k in dictus.keyboard.duoKeyPlane dictus.keyboard.duoGridHeights; do xcrun simctl spawn $U defaults write $P $k -bool YES; done
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep 4; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
rec() { # name display seconds [action...]
  local n=$1 d=$2 t=$3; shift 3
  xcrun simctl io $U recordVideo --display=$d --codec=h264 --force $C/$n.mp4 >/dev/null 2>&1 & local rp=$!
  sleep 1.5; [ $# -gt 0 ] && { "$@"; }; sleep $t; kill -INT $rp; wait $rp 2>/dev/null; sleep 0.5; }
tapU() { $S/bin/hosttap $U 629 732 669 951; }   # 123, open upright (switch on)
tapT() { $S/bin/hosttap $U 126 855 669 951; }   # 123, open turned (switch on)
H rotate portrait; H angle 180
xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1
xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8
rec l2-ouvert-droit 3 3
H rotate landscape-left;  rec l3-ouvert-tourne 3 3
H angle 0;                rec l4-plie-tourne 1 3
H rotate portrait;        rec l1-exterieur 1 3
H angle 180;              rec n2-ouvert-droit 3 3 tapU
H angle 0;                rec n1-exterieur 1 3
H rotate landscape-left;  rec n4-plie-tourne 1 3
xcrun simctl io $U screenshot --display=1 $C/n4-check.png >/dev/null 2>&1
H rotate portrait; H angle 180; H rotate landscape-left; sleep 3
rec n3-ouvert-tourne 3 3 tapT
H rotate portrait; H angle 0
