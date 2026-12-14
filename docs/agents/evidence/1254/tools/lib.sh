#!/bin/zsh
# lib.sh: helpers for the #1190 proofs (sourced). After #1161's duo.sh and #1181's lib.sh.
# S = this scratchpad; U = the simulator; APP = the DictusApp build to install.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1190-duo-split--24158f5d2de18d60/ae530900-40f2-4f38-b063-4a814f4f8c78/scratchpad
U=$(cat $S/udid)
OUT=${OUT:-$S/proofs}; mkdir -p $OUT
D() { echo "$HOME/Library/Developer/CoreSimulator/Devices/$U/data"; }
# keyboards: Dictus first in the device's keyboard list, written with the device shut down
# (docs/agents/simulator.md section 8), then boot.
keyboards() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 2
  python3 -I - "$(D)/Library/Preferences/.GlobalPreferences.plist" <<'PY'
import plistlib, sys, os
p = sys.argv[1]
d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
d['AppleKeyboards'] = ['com.pivi.dictus.keyboard', 'fr_FR@sw=AZERTY-French;hw=Automatic', 'emoji@sw=Emoji']
d['AppleKeyboardsExpanded'] = 1
d['AppleLanguages'] = ['fr-FR', 'en-GB']
d['AppleLocale'] = 'fr_FR'
plistlib.dump(d, open(p, 'wb'))
print('keyboards', d['AppleKeyboards'])
PY
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; sleep 4
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
  xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
}
GROUPDIR() { xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus; }
# setk <key> <YES|NO>: a Bool in the App Group, as the app's switch or the ☰ pill writes it.
setk() { xcrun simctl spawn $U defaults write "$(GROUPDIR)/Library/Preferences/group.solutions.pivi.dictus" $1 -bool $2; }
getk() { xcrun simctl spawn $U defaults read "$(GROUPDIR)/Library/Preferences/group.solutions.pivi.dictus" $1 2>&1; }
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep 3; }
cover() { H rotate portrait; H angle 0; }
coverturned() { H rotate portrait; H angle 0; H rotate landscape-left; }
upright() { H rotate portrait; H angle 180; }
turned() { H rotate portrait; H angle 180; H rotate landscape-left; }
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
fresh() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep ${HOSTWAIT:-8}; }
host() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep ${HOSTWAIT:-8}; }
# shot <name> <display>: display 1 = cover, 3 = inner panel (#785 study).
shot() { sleep 1; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1; echo $OUT/$1.png; }
# Taps on the inner panel only (hosttap's reach). Upright: a point (x, y) of the 951x669 scene
# is (y, 951 - x) on the panel's portrait frame. Turned: the point itself (669x951).
TW() { $S/bin/hosttap $U $2 $((951 - $1)) 669 951 1 120 ${3:-60} 2>/dev/null; sleep 1.5; }
TT() { $S/bin/hosttap $U $1 $2 669 951 1 120 ${3:-60} 2>/dev/null; sleep 1.5; }
stamp() { date "+%Y-%m-%d %H:%M:%S"; }
logs() { xcrun simctl spawn $U log show --debug --info --style compact --start "$1" \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $2 2>&1; }
# AXe 2.2.0 (hosttap does nothing under this Xcode 27.2): a tap on the active screen, in that
# screen's scene points. AT x y; ATL label; ADESC = accessibility tree.
AXE=$S/axe/axe
ascreen() { $AXE displays --udid $U | awk '/^Active/{getline; print $2" "$3}'; }
AT() { set -- $1 $2 $(ascreen); $AXE tap -x $1 -y $2 --input-mode selected --screen-id $3 --screen-uuid $4 --udid $U >/dev/null 2>&1; sleep ${TAPWAIT:-1.5}; }
ALONG() { set -- $1 $2 $3 $(ascreen); $AXE touch -x $1 -y $2 --down --up --delay $3 --input-mode selected --screen-id $4 --screen-uuid $5 --udid $U >/dev/null 2>&1; sleep 1.5; }
ADESC() { $AXE describe-ui --udid $U; }
