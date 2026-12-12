#!/bin/zsh
# lib.sh: helpers for the #1190 proofs (sourced). After #1161's duo.sh and #1181's lib.sh.
# S = this scratchpad; U = the simulator; APP = the DictusApp build to install.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-fix-1232-duo-folded-tur-22e1bfb69f1f9425/353f37e9-2c80-4cd0-8ec0-a81c1658a725/scratchpad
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
# #1232: axe 2.2.0 (release binary, scratchpad), physical taps bound to one screen. hosttap's
# legacy HID route is lost on Xcode 27.2 (same as #1230 found for axe's default tap).
AXE=$S/axe-dl/x/axe
COVER_UUID=DA890FBD-60F3-45C0-87B6-F4731D5C0B7E; INNER_UUID=1DF720B0-A972-401D-A04D-9DF4F62F90ED
tapc() { $AXE tap -x $1 -y $2 --tap-style physical --input-mode selected --screen-id 1 --screen-uuid $COVER_UUID --udid $U >/dev/null 2>&1 || echo "tapc $1 $2 refused"; sleep 1.5; }
tapi() { $AXE tap -x $1 -y $2 --tap-style physical --input-mode selected --screen-id 3 --screen-uuid $INNER_UUID --udid $U >/dev/null 2>&1 || echo "tapi $1 $2 refused"; sleep 1.5; }
# tapl <label>: tap, on the cover, the element whose accessibility label starts with <label>.
tapl() { local p; p=$($AXE describe-ui --udid $U 2>/dev/null | python3 -I $S/tools/find.py "$1"); [ -z "$p" ] && { echo "no '$1'"; return 1; }; echo "tap '$1' at $p"; tapc ${=p}; }
# kbfirst <dictus|hinge>: which keyboard comes up first (device shut down, rebooted).
kbfirst() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 2
  python3 -I - "$(D)/Library/Preferences/.GlobalPreferences.plist" "$1" <<'PY'
import plistlib, sys
p, first = sys.argv[1], sys.argv[2]
d = plistlib.load(open(p, 'rb'))
fr = 'fr_FR@sw=AZERTY-French;hw=Automatic'
ids = {'dictus': 'com.pivi.dictus.keyboard', 'hinge': 'study.kbprobe.hingekbd', 'apple': 'fr_FR@sw=AZERTY-French;hw=Automatic'}
others = [v for k, v in ids.items() if k != first]
d['AppleKeyboards'] = [ids[first]] + [x for x in [fr, 'emoji@sw=Emoji'] + others if x != ids[first]]
plistlib.dump(d, open(p, 'wb'))
print('keyboards', d['AppleKeyboards'])
PY
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; sleep 4
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
  xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
}
# hostframe <since> : KbProbe's last host keyboard frame since then.
hostframe() { xcrun simctl spawn $U log show --style compact --start "$1" --predicate 'subsystem == "kbprobe"' 2>/dev/null | grep -oE "KBPROBE kb DidShow endScreen=[^ ]+" | tail -1 | sed 's/.*endScreen=//'; }
# pathA / pathC: the keyboard opened folded and turned, or turned while up on the folded cover.
pathA() { coverturned; fresh; sleep 2; }
pathC() { cover; fresh; H rotate landscape-left; sleep 2; }
pathB() { upright; fresh; H angle 0; H rotate landscape-left; sleep 2; }
# kill_hinge: the probe keyboard's process in this simulator only (as kill_kb does for Dictus).
kill_hinge() { pid=$(ps ax -o pid,command | grep "[H]ingeKbd.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
hview() { xcrun simctl spawn $U log show --style compact --start "$1" --predicate 'subsystem == "hingekbd"' 2>/dev/null | grep -oE "view=[0-9x]+ window=[^ ]+" | tail -1; }
