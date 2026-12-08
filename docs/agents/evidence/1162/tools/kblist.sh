#!/bin/zsh
# kblist.sh <udid> dictus|apple: shut down, put that keyboard first, boot.
U=$1; xcrun simctl shutdown $U 2>/dev/null
P=$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist
python3 -I - "$P" "$2" <<'PY'
import plistlib, sys
p, which = sys.argv[1], sys.argv[2]
d = plistlib.load(open(p, 'rb'))
dictus, apple = 'com.pivi.dictus.keyboard', 'fr_FR@sw=AZERTY-French;hw=Automatic'
d['AppleKeyboards'] = ([dictus, apple] if which == 'dictus' else [apple, dictus]) + ['emoji@sw=Emoji']
d['AppleKeyboardsExpanded'] = 1
plistlib.dump(d, open(p, 'wb'))
PY
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; sleep 5
