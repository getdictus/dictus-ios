#!/bin/bash
# ipad.sh <app> <tag> [plan]: iPad Pro 11": installs, plays plans/<plan>.txt, captures the screen during it
S=<scratch>; cd $S; U=$(cat udid-ipad); O=runs/$2-${3:-vue}; mkdir -p $O; : > $O/host.tsv
if [ "$(xcrun simctl list devices booted | grep -c $U)" = 0 ]; then
python3 prefs.py $U dictus; python3 - <<'P'
import plistlib,os
u=open('udid-ipad').read().strip(); p=os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{u}/data/Library/Preferences/.GlobalPreferences.plist")
d=plistlib.load(open(p,'rb')); d["AppleKeyboards"]=["com.pivi.dictus.keyboard"]; plistlib.dump(d,open(p,'wb'))
P
xcrun simctl boot $U; xcrun simctl bootstatus $U | tail -1; fi
[ "$1" = - ] || ./install-ipad.sh $1 | sed -n 3p; sleep 3
xcrun simctl terminate $U dev.s614.host 2>/dev/null
SIMCTL_CHILD_S614_LOG=$S/$O/host.tsv xcrun simctl launch $U dev.s614.host >/dev/null; sleep 1
SIMCTL_CHILD_HID_W=834 SIMCTL_CHILD_HID_H=1210 xcrun simctl spawn $U $S/hid/hid2 $S/plans/${3:-vue}.txt $S/$O/runner.tsv $S/stop & h=$!
sleep ${SHOT:-3.6}; xcrun simctl io $U screenshot $S/$O/vue.png >/dev/null 2>&1; wait $h; sleep 1; echo "IPAD $2 ${3:-vue} $(date +%T)"
