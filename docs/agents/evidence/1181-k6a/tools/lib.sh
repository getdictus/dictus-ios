#!/bin/zsh
# lib.sh for K6a (#1181) proofs, after the #1181 study's tools/lib.sh. Source with U (udid) set.
# No process is ever killed or terminated: every fresh keyboard comes from a reboot of this
# thread's own simulator; logs are read with `log show`.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1181-ipad-k6a-t-25a07f9ff14bcd06/44647589-f098-473e-b378-435cb1abbeec/scratchpad
B=$S/bin
D() { echo "$HOME/Library/Developer/CoreSimulator/Devices/$U/data"; }
stamp() { date "+%Y-%m-%d %H:%M:%S"; }
# fresh <dictus|apple> <on|off> <1|4>: with the device shut down, write the keyboard list and the
# « Clavier iPad » switch into the App Group's plist, boot, turn to <orientation>.
fresh() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 3
  python3 -I - "$(D)/Library/Preferences/.GlobalPreferences.plist" "$1" "$GROUP/Library/Preferences/group.solutions.pivi.dictus.plist" "$2" <<'PY'
import plistlib, sys, os
p, first, g, sw = sys.argv[1:5]
d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
fr = 'fr_FR@sw=AZERTY-French;hw=Automatic'
dictus = 'com.pivi.dictus.keyboard'
d['AppleKeyboards'] = {'dictus': [dictus, fr, 'emoji@sw=Emoji'], 'apple': [fr, 'emoji@sw=Emoji', dictus]}[first]
d['AppleKeyboardsExpanded'] = 1
d['AppleLanguages'] = ['fr-FR', 'en-GB']
d['AppleLocale'] = 'fr_FR'
plistlib.dump(d, open(p, 'wb'))
gd = plistlib.load(open(g, 'rb')) if os.path.exists(g) else {}
gd['dictus.keyboard.iPadLayout'] = (sw == 'on')
os.makedirs(os.path.dirname(g), exist_ok=True)
plistlib.dump(gd, open(g, 'wb'))
print('keyboards', d['AppleKeyboards'][0], 'iPadLayout', gd['dictus.keyboard.iPadLayout'])
PY
  xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; sleep 5
  xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
  [ "$3" = 4 ] && { $B/rotate $U 4; sleep 3; }
  true
}
logs() { xcrun simctl spawn $U log show --debug --info --style compact --start "$1" \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $2 2>&1; }
host() { xcrun simctl launch $U study.kbprobe "$@" >/dev/null; sleep ${HOSTWAIT:-8}; }
shot() { xcrun simctl io $U screenshot $1 >/dev/null 2>&1; }
# fullaccess: grant Dictus's Full Access (TCC kTCCServiceKeyboardNetwork, the service tccd names
# for a keyboard's open access) in this simulator's TCC.db, with the device shut down.
fullaccess() {
  xcrun simctl shutdown $U 2>/dev/null; sleep 3
  for c in com.pivi.dictus.keyboard com.pivi.dictus; do
    sqlite3 "$(D)/Library/TCC/TCC.db" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, flags) VALUES ('kTCCServiceKeyboardNetwork', '$c', 0, 2, 2, 1, 0);"
  done
  sqlite3 "$(D)/Library/TCC/TCC.db" "SELECT service, client, auth_value FROM access WHERE service LIKE '%Keyboard%';"
}
