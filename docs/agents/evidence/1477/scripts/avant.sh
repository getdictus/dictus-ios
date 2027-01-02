# avant.sh <app> <run name>: the « before » series, on Dictus. Same command after the fix, with the new app in apps/.
cd <scratch>; U=$(cat udid); xcrun simctl shutdown $U 2>/dev/null
python3 prefs.py $U dictus; python3 - <<'P'
import plistlib,os
u=open('udid').read().strip(); p=os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{u}/data/Library/Preferences/.GlobalPreferences.plist")
d=plistlib.load(open(p,'rb')); d["AppleKeyboards"]=["com.pivi.dictus.keyboard"]; plistlib.dump(d,open(p,'wb'))
P
xcrun simctl boot $U; xcrun simctl bootstatus $U | tail -1; ./install.sh $1 | sed -n 3p; sleep 3
cp plans/avant.txt plans/$2.txt; ./run.sh $2; xcrun simctl shutdown $U
