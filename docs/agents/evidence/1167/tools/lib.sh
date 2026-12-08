#!/bin/zsh
# lib.sh: helpers for the iPad keyboard study (#783 / #125). Throwaway study tools.
# Source it with U (udid) and OUT (output folder) set.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-docs-ipad-keyboard-audi-ebdf8c8e617cab02/41b1c39c-6774-4476-8426-696d125b2880/scratchpad
now() { date +%H:%M:%S; }
gpref() { echo "$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist"; }
# keyboards <first> : write the keyboard list with the device shut down (simulator.md section 8)
keyboards() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 2
  python3 -I - "$(gpref)" "$1" <<'PY'
import plistlib, sys, os
p, first = sys.argv[1], sys.argv[2]
d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
fr = 'fr_FR@sw=AZERTY-French;hw=Automatic'
dictus = 'com.pivi.dictus.keyboard'
d['AppleKeyboards'] = [dictus, fr, 'emoji@sw=Emoji'] if first == 'dictus' else [fr, 'emoji@sw=Emoji', dictus]
d['AppleKeyboardsExpanded'] = 1
d['AppleLanguages'] = ['fr-FR', 'en-GB']
d['AppleLocale'] = 'fr_FR'
plistlib.dump(d, open(p, 'wb'))
print('keyboards', d['AppleKeyboards'])
PY
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
  xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
}
startlog() { xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
  LOGPID=$!; sleep 2; }
stoplog() { kill $LOGPID 2>/dev/null; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; }
# fresh <bundle> [args]: restart the host and the keyboard extension
fresh() { local b=$1; shift; xcrun simctl terminate $U study.kbprobe 2>/dev/null; xcrun simctl terminate $U study.kbprobe.phone 2>/dev/null
  kill_kb; sleep 1; xcrun simctl launch $U $b "$@" >/dev/null; sleep 7; }
# step <name>: wait, screenshot, slice the log since $T
step() {
  sleep ${WAIT:-3}; xcrun simctl io $U screenshot $OUT/$1.png >/dev/null 2>&1
  awk -v t="$T" '{ split($2,a,"."); if (a[1] >= t) print }' $OUT/stream.log | grep -E "computeKbHeight|heightRecalc|viewWillTransition|reloadLayout_begin|viewDidAppear_settled|layoutSnapshot_2000ms|KBPROBE kb DidShow|KBPROBE kb DidChangeFrame|KBPROBE state why=(kb:DidShow|kb:DidChangeFrame|sceneGeometry|transitionDone|focus)" \
    | sed -E 's/^[0-9-]+ //; s/ (Db|Df|I |E ) +[A-Za-z]+\[[0-9:a-f]+\]//; s/\[com.pivi.dictus:[a-z]+\] diagnosticProbe component=KeyboardViewController //; s/\[kbprobe:probe\] //' | cut -c1-700 > $OUT/$1.log
  echo "$1: $(grep computeKbHeight $OUT/$1.log | tail -1 | grep -oE 'grid=[0-9.]+ total=[0-9.]+|landscape=[a-z]+|idiomT=[0-9]+|idiomD=[0-9]+|ipadLayout=[a-z]+|compat=[a-z]+|view=[0-9x]+' | tr '\n' ' ') | kb: $(grep 'KBPROBE kb' $OUT/$1.log | tail -1 | grep -oE 'inWindow=[0-9,x-]+|notifScreen=[0-9x]+' | tr '\n' ' ') | host: $(grep 'KBPROBE state' $OUT/$1.log | tail -1 | grep -oE 'sceneScreen=[0-9x]+|window=[0-9x]+|idiom=[0-9]+' | tr '\n' ' ')"
}
