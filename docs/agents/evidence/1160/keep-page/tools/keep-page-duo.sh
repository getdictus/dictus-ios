#!/bin/zsh
# keep-page-duo.sh <label> <DictusApp.app>: 123 and caps lock set on the open (wide) inner panel,
# then fold (cover) and unfold; number row off and on.
S=${0:h}; U=$(cat $S/udid-duo); L=$1; APP=$2; OUT=$S/run/keep-page-duo-$L; mkdir -p $OUT
GROUP=$(cat $S/group-duo)
xcrun simctl terminate $U study.kbprobe 2>/dev/null
xcrun simctl install $U $APP || exit 1
plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep 4; }
# Inner panel, wide pose: a point (x, y) of the 951x669 scene is (y, 951 - x) on the panel's portrait frame.
T() { $S/bin/hosttap $U $2 $((951 - $1)) 669 951 ${3:-1} 120; sleep 1.2; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8; }
now() { date +%H:%M:%S; }
shot() { sleep 0.5; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T0" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "viewWillTransition|orientationMismatch|numberRowMismatch|reloadLayout_begin|computeKbHeight" | grep -v KBPROBE \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=KeyboardViewController //' | cut -c1-260 > $OUT/$1.log
  T0=$(now); }
for row in off on; do
  xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.numberRowEnabled -bool $([ $row = on ] && echo YES || echo NO)
  H rotate portrait; H angle 180
  fresh; T0=$(now)
  T 260 633;         shot row$row-1a-123-open 3
  H angle 0;         shot row$row-1b-123-folded 1
  H angle 180;       shot row$row-1c-123-unfolded 3
  T 260 633          # ABC: back to the letters
  T 193 593 2;       shot row$row-3a-capslock-open 3
  H angle 0;         shot row$row-3b-capslock-folded 1
  H angle 180;       shot row$row-3c-capslock-unfolded 3
  T 193 593          # caps lock off
done
H angle 0
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
