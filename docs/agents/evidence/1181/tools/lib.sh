#!/bin/zsh
# lib.sh: helpers for #1181 (after #1167's). Source with U (udid) set. No process is ever killed:
# a fresh keyboard comes from a reboot of the study's own simulator, and logs are read with `log show`.
S=${S:-/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-docs-1181-ipad-toolbar--4cb621b81b8986df/e0ff4edd-ae12-42c2-aacd-143da9bb8043/scratchpad}
APP=${APP:-/Users/pierre/.t3/worktrees/dictus/docs-1181-ipad-toolbar--4cb621b81b8986df/build/DerivedData/Build/Products/Debug-iphonesimulator/DictusApp.app}
now() { date +%H:%M:%S; }
D() { echo "$HOME/Library/Developer/CoreSimulator/Devices/$U/data"; }
# keyboards <dictus|apple|hinge>: write the keyboard list with the device shut down (simulator.md 8), boot.
keyboards() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 2
  python3 -I - "$(D)/Library/Preferences/.GlobalPreferences.plist" "$1" <<'PY'
import plistlib, sys, os
p, first = sys.argv[1], sys.argv[2]
d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
fr = 'fr_FR@sw=AZERTY-French;hw=Automatic'
dictus, hinge = 'com.pivi.dictus.keyboard', 'study.kbprobe.hingekbd'
lists = {'dictus': [dictus, fr, 'emoji@sw=Emoji'], 'apple': [fr, 'emoji@sw=Emoji', dictus], 'hinge': [hinge, fr, 'emoji@sw=Emoji']}
d['AppleKeyboards'] = lists[first]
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
R() { $S/bin/rotate $U $1; sleep 3; }
# logs <since "YYYY-MM-DD HH:MM:SS"> <out>: the probe and Dictus lines since then (log show, no stream to stop).
stamp() { date "+%Y-%m-%d %H:%M:%S"; }
logs() { xcrun simctl spawn $U log show --debug --info --style compact --start "$1" \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe" OR subsystem == "hingekbd"' > $2 2>&1; }
host() { xcrun simctl terminate $U study.kbprobe 2>/dev/null; sleep 1; xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep ${HOSTWAIT:-7}; }
shot() { xcrun simctl io $U screenshot $1 >/dev/null 2>&1; }
