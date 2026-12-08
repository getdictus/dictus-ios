#!/bin/zsh
# mkdev.sh <name> <devicetype> <runtime>: create, set the keyboard list (Dictus first), slim, boot. Prints the udid.
U=$(xcrun simctl create "$1" "$2" "$3") || exit 1
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; sleep 5; xcrun simctl shutdown $U
P=$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist
python3 -I - "$P" <<'PY'
import plistlib, sys
p = sys.argv[1]
d = plistlib.load(open(p, 'rb'))
d['AppleKeyboards'] = ['com.pivi.dictus.keyboard', 'fr_FR@sw=AZERTY-French;hw=Automatic', 'emoji@sw=Emoji']
d['AppleKeyboardsExpanded'] = 1
plistlib.dump(d, open(p, 'wb'))
PY
command -v simslim >/dev/null && simslim on $U --keep com.apple.remindd >/dev/null 2>&1
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1
echo $U
