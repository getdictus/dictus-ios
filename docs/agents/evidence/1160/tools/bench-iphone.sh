#!/bin/zsh
# bench-iphone.sh <label> <DictusApp.app>: install, then the keyboard in each pose, row off and on.
# Per step: a screenshot and the Dictus/probe log lines of that step.
S=${0:h}; U=$(cat $S/udid-iphone); L=$1; APP=$2; OUT=$S/run/iphone-$L; mkdir -p $OUT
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
step() { # name; the action ran just before; wait, shoot, slice
  sleep 3; xcrun simctl io $U screenshot $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "computeKbHeight|orientationMismatch|numberRowMismatch|viewWillTransition|reloadLayout_begin|viewWillAppear_entry|viewDidAppear_settled|layoutSnapshot_2000ms|KBPROBE kb DidShow|KBPROBE kb DidChangeFrame" \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=KeyboardViewController //; s/\[kbprobe:probe\] //' | cut -c1-400 > $OUT/$1.log
  echo "$1: $(grep -c computeKbHeight $OUT/$1.log) computeKbHeight, last: $(grep computeKbHeight $OUT/$1.log | tail -1 | grep -oE 'grid=[0-9.]+ total=[0-9.]+|landscape=[a-z]+|numberRow=[a-z]+|orientSource=[a-zA-Z]+' | tr '\n' ' ')"
}
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; }
launch() { xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep 6; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; launch "$@"; }
hidden() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; sleep 2; launch "$@"; }
for row in off on; do
  xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.numberRowEnabled -bool $([ $row = on ] && echo YES || echo NO)
  T=$(now); fresh;                       step row$row-1-fresh-portrait
  T=$(now); N landscape;                 step row$row-2-hot-to-landscape
  T=$(now); N portrait;                  step row$row-3-hot-to-portrait
  T=$(now); fresh -orient landscape;     step row$row-4-fresh-landscape
  # Hidden, then shown in the other orientation, the extension process alive (its memory stale).
  T=$(now); hidden;                      step row$row-5-warm-portrait-after-landscape
  T=$(now); hidden -orient landscape;    step row$row-6-warm-landscape-after-portrait
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
