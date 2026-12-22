#!/bin/zsh
# band.sh: what iPadOS adds around a 338 pt third-party keyboard (padkbd) on a Home-button iPad.
S=${0:A:h:h}; O=$S/run/ipad9-band
sed "s#\$S/bin/KbProbe.app#\$S/binx/KbProbe.app#" $S/tools/start.sh > $S/tools/startx.sh
zsh $S/tools/startx.sh ipad9-band iPad-9th-generation iOS-27-2 | tail -1; U=$(cat $O/udid)
xcrun simctl shutdown $U
python3 -I - "$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist" <<'P'
import plistlib, sys
d = plistlib.load(open(sys.argv[1], 'rb'))
d['AppleKeyboards'] = ['study.kbprobe.padkbd', 'fr_FR@sw=AZERTY-French;hw=Automatic', 'emoji@sw=Emoji']
plistlib.dump(d, open(sys.argv[1], 'wb'))
P
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl launch $U study.kbprobe; sleep 9; xcrun simctl io $U screenshot $O/portrait.png
axe rotate left --udid $U; xcrun simctl terminate $U study.kbprobe; xcrun simctl launch $U study.kbprobe
sleep 7; xcrun simctl io $U screenshot $O/landscape.png
xcrun simctl shutdown $U; xcrun simctl delete $U && echo "band done"
