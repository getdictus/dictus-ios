#!/bin/zsh
# setup.sh: Dictus first in the keyboard list, French, written with the device shut down
# (simulator.md section 8); then boot, freeze the status bar, install the probe.
S=${0:A:h:h}; U=$(cat $S/udid)
P=$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist
xcrun simctl shutdown $U 2>/dev/null; sleep 2
python3 -I - "$P" <<'PY'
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
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
xcrun simctl install $U $S/KbProbe.app
