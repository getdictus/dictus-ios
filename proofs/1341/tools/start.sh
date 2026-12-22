#!/bin/zsh
# start.sh <slug> <device type suffix> <runtime suffix>: creates a slimmed iPad simulator (French,
# Apple's AZERTY first), installs KbProbe, writes the udid to run/<slug>/udid.
S=${0:A:h:h}; O=$S/run/$1; mkdir -p $O
U=$(xcrun simctl create "docs/1338-ipad-keyboard-audit" com.apple.CoreSimulator.SimDeviceType.$2 com.apple.CoreSimulator.SimRuntime.$3) || exit 1
echo $U > $O/udid
mkdir -p "$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences"
python3 -I - "$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist" <<'PY'
import plistlib, sys, os
p = sys.argv[1]; d = plistlib.load(open(p, 'rb')) if os.path.exists(p) else {}
d.update(AppleKeyboards=['fr_FR@sw=AZERTY-French;hw=Automatic', 'el_GR@sw=Greek;hw=Automatic', 'emoji@sw=Emoji'], AppleKeyboardsExpanded=1,
         AppleLanguages=['fr-FR', 'en-GB'], AppleLocale='fr_FR')
plistlib.dump(d, open(p, 'wb'))
PY
simslim on $U --keep com.apple.remindd | tail -2
xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --wifiBars 3
xcrun simctl install $U $S/bin/KbProbe.app && echo "ready $U"
