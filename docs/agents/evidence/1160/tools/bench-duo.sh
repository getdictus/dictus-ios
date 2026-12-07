#!/bin/zsh
# bench-iphone.sh <label> <DictusApp.app>: install, then the keyboard in each pose, row off and on.
# Per step: a screenshot and the Dictus/probe log lines of that step.
S=${0:h}; U=$(cat $S/udid-duo); L=$1; APP=$2; OUT=$S/run/duo-$L; mkdir -p $OUT
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }
now() { date +%H:%M:%S; }
xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
xcrun simctl terminate $U study.kbprobe 2>/dev/null
xcrun simctl install $U $APP && xcrun simctl install $U $S/bin/KbProbe.app || exit 1
plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus groups | awk '/group.solutions.pivi.dictus/ {print $2}')
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep 6; }
step() { # name display
  sleep 3; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "computeKbHeight|orientationMismatch|numberRowMismatch|viewWillTransition|reloadLayout_begin|viewWillAppear_entry|viewDidAppear_settled|layoutSnapshot_2000ms|KBPROBE kb DidShow|KBPROBE kb DidChangeFrame" \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=KeyboardViewController //; s/\[kbprobe:probe\] //' | cut -c1-400 > $OUT/$1.log
  echo "$1: $(grep -c computeKbHeight $OUT/$1.log) computeKbHeight, last: $(grep computeKbHeight $OUT/$1.log | tail -1 | grep -oE 'grid=[0-9.]+ total=[0-9.]+|landscape=[a-z]+|numberRow=[a-z]+|orientSource=[a-zA-Z]+' | tr '\n' ' ')"
}
for row in off on; do
  xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.numberRowEnabled -bool $([ $row = on ] && echo YES || echo NO)
  H rotate portrait; H angle 0; sleep 3
  T=$(now); fresh;                    step row$row-1-folded-fresh 1
  T=$(now); H angle 180;              step row$row-2-hot-unfold-wide 3
  T=$(now); H rotate landscape-left;  step row$row-3-hot-rotate-tall 3
  T=$(now); H rotate portrait;        step row$row-4-hot-rotate-wide 3
  T=$(now); H angle 0;                step row$row-5-hot-fold-cover 1
  H angle 180; sleep 3
  T=$(now); fresh;                    step row$row-6-open-wide-fresh 3
  H rotate landscape-left; sleep 3
  T=$(now); fresh;                    step row$row-7-open-tall-fresh 3
  H rotate portrait; H angle 0; sleep 3
done
kill $LOGPID
