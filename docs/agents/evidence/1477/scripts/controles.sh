#!/bin/bash
# controles.sh <app> <tag>: every non-series check on one app, one boot. Run it under heavy.sh + caffeinate -ims, for develop then for the fix.
S=<scratch>; cd $S; U=$(cat udid); A=$1; T=$2; HID=$S/hid/hid2
xcrun simctl shutdown $U 2>/dev/null; python3 prefs.py $U dictus; python3 - <<'P'
import plistlib,os
u=open('udid').read().strip(); p=os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{u}/data/Library/Preferences/.GlobalPreferences.plist")
d=plistlib.load(open(p,'rb')); d["AppleKeyboards"]=["com.pivi.dictus.keyboard"]; plistlib.dump(d,open(p,'wb'))
P
xcrun simctl boot $U; xcrun simctl bootstatus $U | tail -1; ./install.sh $A | sed -n 3p; sleep 3
xcrun simctl status_bar $U override --time 9:41 --batteryState charged --batteryLevel 100
G=$(cat group); P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"
serie() { O=runs/$T-$1; mkdir -p $O; : > $O/host.tsv; xcrun simctl terminate $U dev.s614.host 2>/dev/null
  SIMCTL_CHILD_S614_LOG=$S/$O/host.tsv xcrun simctl launch $U dev.s614.host >/dev/null; sleep 1
  xcrun simctl spawn $U $HID $S/plans/$1.txt $S/$O/runner.tsv $S/stop; echo "RUN $T-$1 exit $? $(date +%T)"; sleep 1; }
photo() { O=runs/$T-$1; mkdir -p $O; : > $O/host.tsv; xcrun simctl terminate $U dev.s614.host 2>/dev/null
  SIMCTL_CHILD_S614_LOG=$S/$O/host.tsv xcrun simctl launch $U dev.s614.host >/dev/null; sleep 1
  xcrun simctl spawn $U $HID $S/plans/$1.txt $S/$O/runner.tsv $S/stop & h=$!
  sleep 3.6; xcrun simctl io $U screenshot $S/$O/$1.png >/dev/null 2>&1; echo "PHOTO $T-$1 $(date +%T)"; wait $h; sleep 1; }
serie controles
for c in cap-j cap-n-accents cap-e-accents; do photo $c; done
xcrun simctl spawn $U defaults write "$P" dictus.keyboard.swipeTyping -bool true
serie glisse
xcrun simctl shutdown $U
