#!/bin/zsh
# keep-page.sh <label> <DictusApp.app>: 123, #+=, caps lock and a single shift, each across
# portrait -> landscape -> portrait with the keyboard up; number row off and on.
S=${0:h}; U=$(cat $S/udid-iphone); L=$1; APP=$2; OUT=$S/run/keep-page-$L; mkdir -p $OUT
GROUP=$(cat $S/group-iphone)
xcrun simctl terminate $U study.kbprobe 2>/dev/null
xcrun simctl install $U $APP || exit 1
plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
T() { $S/bin/hosttap $U $1 $2 402 874 ${3:-1} 120; sleep 1.2; }
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; sleep 3; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep 7; }
now() { date +%H:%M:%S; }
shot() { sleep 0.5; xcrun simctl io $U screenshot $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T0" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "viewWillTransition|orientationMismatch|numberRowMismatch|reloadLayout_begin|computeKbHeight" | grep -v KBPROBE \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=KeyboardViewController //' | cut -c1-260 > $OUT/$1.log
  T0=$(now); }
SHIFT=(30 719); KEY123=(28 773)
for row in off on; do
  xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.numberRowEnabled -bool $([ $row = on ] && echo YES || echo NO)
  fresh; T0=$(now)
  T $KEY123;            shot row$row-1a-123-portrait
  N landscape;          shot row$row-1b-123-landscape
  N portrait;           shot row$row-1c-123-portrait-back
  T $SHIFT;             shot row$row-2a-symbols2-portrait
  N landscape;          shot row$row-2b-symbols2-landscape
  N portrait;           shot row$row-2c-symbols2-portrait-back
  T $KEY123;            # ABC: back to the letters
  T $SHIFT 2;           shot row$row-3a-capslock-portrait
  N landscape;          shot row$row-3b-capslock-landscape
  N portrait;           shot row$row-3c-capslock-portrait-back
  T $SHIFT;             # caps lock off
  T $SHIFT;             shot row$row-4a-shift-portrait
  N landscape;          shot row$row-4b-shift-landscape
  N portrait;           shot row$row-4c-shift-portrait-back
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
