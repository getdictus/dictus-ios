#!/bin/bash
# sim.sh <udid>: French device, Apple French AZERTY and Dictus enabled. Boots, stops, writes, boots.
set -e
U=$1; P="$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist"
simslim on $U --keep com.apple.remindd 2>&1 | tail -2 || true
xcrun simctl boot $U 2>/dev/null || true
perl -e 'alarm 400; exec @ARGV' xcrun simctl bootstatus $U | tail -1
xcrun simctl shutdown $U
python3 - "$P" <<'PY'
import plistlib,sys
d=plistlib.load(open(sys.argv[1],'rb'))
d['AppleLanguages']=['fr-FR'];d['AppleLocale']='fr_FR'
d['AppleKeyboards']=['fr_FR@sw=AZERTY-French;hw=Automatic','com.pivi.dictus.keyboard'];d['AppleKeyboardsExpanded']=1
plistlib.dump(d,open(sys.argv[1],'wb'))
PY
xcrun simctl boot $U
perl -e 'alarm 400; exec @ARGV' xcrun simctl bootstatus $U | tail -1
