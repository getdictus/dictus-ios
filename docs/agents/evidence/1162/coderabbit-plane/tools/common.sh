# common.sh: sourced by the #1158 drivers. Needs U, OUT, S.
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }
now() { date +%H:%M:%S; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
setup() { # app
  xcrun simctl bootstatus $U -b >/dev/null 2>&1
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
  xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
  xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb
  xcrun simctl install $U $1 && xcrun simctl install $U $S/bin/KbProbe.app || exit 1
  plutil -p $1/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
  GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus groups | awk '/group.solutions.pivi.dictus/ {print $2}')
  xcrun simctl spawn $U log stream --level debug --style compact \
    --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
  LOGPID=$!; sleep 2
}
pref() { xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus "$1" -bool "$2"; }
switches() { # on|off: both Duo switches
  local v=NO; [ "$1" = on ] && v=YES
  pref dictus.keyboard.duoKeyPlane $v; pref dictus.keyboard.duoGridHeights $v
}
row() { local v=NO; [ "$1" = on ] && v=YES; pref dictus.numberRowEnabled $v; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep 6; }
hidden() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; sleep 2; xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep 6; }
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; }
step() { # name [display]
  sleep 3
  if [ -n "$2" ]; then xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1
  else xcrun simctl io $U screenshot $OUT/$1.png >/dev/null 2>&1; fi
  awk -v t="$T" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "computeKbHeight|duoGridHeight|planeProbe|orientationMismatch|numberRowMismatch|viewWillTransition|reloadLayout_begin|heightRecalc|viewWillAppear_entry|viewDidAppear_settled|KBPROBE kb DidShow|KBPROBE kb DidChangeFrame" \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=//; s/\[kbprobe:probe\] //' | cut -c1-420 > $OUT/$1.log
  echo "$1: $(grep computeKbHeight $OUT/$1.log | tail -1 | grep -oE 'grid=[0-9.]+ total=[0-9.]+|landscape=[a-z]+|numberRow=[a-z]+|orientSource=[a-zA-Z]+' | tr '\n' ' ') kb=$(grep -oE 'KBPROBE kb Did(Show|ChangeFrame)[^|]*' $OUT/$1.log | tail -1 | grep -oE 'endScreen=[^ ]+' | sed 's/endScreen=//')"
}
