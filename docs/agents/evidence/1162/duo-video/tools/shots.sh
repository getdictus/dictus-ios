#!/bin/zsh
# shots.sh <off|on>: the four postures, letters then 123, both Duo switches off or on.
# 123 is tapped on the open panel upright (the tap helper reaches the inner panel only),
# then kept across the rotation and the fold (#1160 keeps the page across a transition).
S=${0:h:h}; U=$(cat $S/udid); OUT=$S/out/captures; mkdir -p $OUT $S/out/logs; st=$1
P=$(cat $S/group)/Library/Preferences/group.solutions.pivi.dictus
v=NO; [ $st = on ] && v=YES
for k in dictus.keyboard.duoKeyPlane dictus.keyboard.duoGridHeights; do xcrun simctl spawn $U defaults write $P $k -bool $v; done
xcrun simctl spawn $U defaults write $P dictus.numberRowEnabled -bool NO
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep 4; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
now() { date +%H:%M:%S; }
xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
xcrun simctl spawn $U log stream --level debug --style compact --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $S/out/logs/stream-$st.log 2>&1 &
LOGPID=$!; sleep 2
shot() { # name display
  sleep 1; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T0" '{ split($2,a,"."); if (a[1] >= t) print }' $S/out/logs/stream-$st.log | grep -E "computeKbHeight|orientationMismatch|reloadLayout_begin|viewWillTransition|KBPROBE kb DidShow|KBPROBE kb DidChangeFrame" \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=//; s/\[kbprobe:probe\] //' | cut -c1-300 > $S/out/logs/$1.log
  echo "$1: $(grep computeKbHeight $S/out/logs/$1.log | tail -1 | grep -oE 'grid=[0-9.]+ total=[0-9.]+') kb=$(grep -oE 'endScreen=[^ ]+' $S/out/logs/$1.log | tail -1)"
  T0=$(now); }
tap123() { if [ $st = on ]; then x=219; y=629; else x=260; y=633; fi
  $S/bin/hosttap $U $y $((951 - x)) 669 951; sleep 1.5; }
tap123turned() { if [ $st = on ]; then x=126; y=855; else x=124; y=856; fi
  $S/bin/hosttap $U $x $y 669 951; sleep 1.5; }
H rotate portrait; H angle 180
xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; T0=$(now)
xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8
shot ouvert-droit-$st-lettres 3
H rotate landscape-left;  shot ouvert-tourne-$st-lettres 3
H angle 0;                shot plie-tourne-$st-lettres 1
H rotate portrait;        shot exterieur-$st-lettres 1
# 123: tapped on the open panel (upright, then again turned: a rotation re-presents the
# keyboard, which goes back to the letters), and carried to the cover by the fold.
H angle 180;              tap123;     shot ouvert-droit-$st-123 3
H angle 0;                            shot exterieur-$st-123 1
# Folded and turned: 123 on the cover (kept by the fold), then the folded device turned.
H rotate landscape-left;              shot plie-tourne-$st-123 1
H rotate portrait; H angle 180; H rotate landscape-left; sleep 3
tap123turned; shot ouvert-tourne-$st-123 3
H rotate portrait; H angle 0
kill $LOGPID
