#!/bin/zsh
# setup_sim.sh <udid>: device shut down -> French, Dictus first in the keyboard list, slimmed, booted, status bar 09:41, debug logs.
set -e
U=$1
P=~/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist
mkdir -p ${P:h}
python3 -I - "$P" <<'PY'
import plistlib, sys, os
p = sys.argv[1]
d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
d['AppleKeyboards'] = ['com.pivi.dictus.keyboard', 'fr_FR@sw=AZERTY-French;hw=Automatic', 'emoji@sw=Emoji']
d['AppleKeyboardsExpanded'] = 1
d['AppleLanguages'] = ['fr-FR']
d['AppleLocale'] = 'fr_FR'
plistlib.dump(d, open(p, 'wb'), fmt=plistlib.FMT_BINARY)
PY
simslim on $U --keep com.apple.remindd
xcrun simctl boot $U 2>/dev/null || true
xcrun simctl bootstatus $U -b >/dev/null
xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
xcrun simctl spawn $U defaults read -g AppleKeyboards
