#!/bin/zsh
# build.sh <tag> : builds the app and its tests as checked out, copies the app, runs the grid tests on an iPhone simulator.
K=~/Library/Caches/k1387/code; . $K/lock.zsh; cd $(cat $K/worktree) || exit 1
T=$1; DD=~/Library/Developer/Xcode/DerivedData/k1387
take
[ -s $K/phone.udid ] || { xcrun simctl create k1387-phone com.apple.CoreSimulator.SimDeviceType.iPhone-17 com.apple.CoreSimulator.SimRuntime.iOS-27-2 > $K/phone.udid; }
U=$(cat $K/phone.udid)
xcodebuild build-for-testing -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,id=$U" -derivedDataPath $DD > $K/build-$T.log 2>&1
rc=$?; echo "build $rc $(date +%T) $(git rev-parse --short HEAD)"; grep -E " error: |\*\* " $K/build-$T.log | sort -u | head -20
[ $rc -eq 0 ] || exit $rc
A=$DD/Build/Products/Debug-iphonesimulator/DictusApp.app; ditto $A $K/$T.app; codesign -d --entitlements - $K/$T.app/PlugIns/DictusKeyboard.appex 2>&1 | grep -c "group.solutions"; plutil -p $K/$T.app/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist
xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null; simslim on $U --keep com.apple.remindd >/dev/null 2>&1
xcodebuild test-without-building -project Dictus.xcodeproj -scheme DictusApp -destination "platform=iOS Simulator,id=$U" -derivedDataPath $DD -only-testing:DictusAppTests/KeyGridWidthTests > $K/test-$T.log 2>&1
echo "test $? $(date +%T)"; grep -aE "error: |Executed|TEST (EXEC|FAIL|SUCC)" $K/test-$T.log | sort -u | cut -c1-260 | head -40
xcrun simctl shutdown $U; echo "BUILD-DONE $T"
