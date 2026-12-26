#!/bin/zsh
# round6.sh : KeyGridWidthTests. old13 = cfcd2817 as pushed; hook13/hookph = cfcd2817 with the new tests and only the variable they set; new13/newmini/newph = the new version. One simulator at a time, the lock given back between runs.
K=~/Library/Caches/k1387/code; cd $(cat $K/worktree) || exit 1; B=fix/1387-ipad-accent-preselect; . $K/lock.zsh
DD=~/Library/Developer/Xcode/DerivedData/k1387; NEW=$(git rev-parse HEAD)
[ -z "$(git status --porcelain)" ] || { echo STOP-DIRTY; exit 1; }
P=com.apple.CoreSimulator; T13="iPad-Pro-13-inch-M5-12GB iOS-26-5"; TM="iPad-mini-A17-Pro iOS-26-5"; TP="iPhone-17 iOS-27-2"
sims() { a=(${=2}); U=$(xcrun simctl create k1387-$1 $P.SimDeviceType.$a[1] $P.SimRuntime.$a[2]); echo $U > $K/round3.udid; }
gone() { xcrun simctl shutdown $U 2>/dev/null; xcrun simctl delete $U && : > $K/round3.udid; }
build() { xcodebuild build-for-testing -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,id=$U" -derivedDataPath $DD > $K/build-$1.log 2>&1; echo "build $? $1 $(git rev-parse --short HEAD) [$(git status --porcelain | tr '\n' ' ')] $(date +%T)"; grep -E " error: " $K/build-$1.log | sort -u | head -5; }
run() { xcrun simctl boot $U 2>/dev/null; xcrun simctl bootstatus $U -b >/dev/null; simslim on $U --keep com.apple.remindd >/dev/null 2>&1
  xcodebuild test-without-building -project Dictus.xcodeproj -scheme DictusApp -destination "platform=iOS Simulator,id=$U" -derivedDataPath $DD -only-testing:DictusAppTests/KeyGridWidthTests > $K/test-$1.log 2>&1
  echo "test $? $1 $(date +%T)"; grep -aE "error: -|Executed" $K/test-$1.log | sed 's|.*KeyGridWidthTests.swift|T|' | sort -u | cut -c1-250 | head -30; }
back() { git checkout -q HEAD -- . ; git checkout -q $B; }
hook() { git checkout -q --detach cfcd2817d && git checkout -q $NEW -- DictusAppTests/KeyGridWidthTests.swift && python3 $K/hook.py || exit 1; }
take; sims mini $TM; build r6mini; run r6mini; give
take; hook; build r6hookmini; run r6hookmini; back; gone; give
take; sims 13 $T13; build r6-13; run r6-13; gone; give
take; sims ph $TP; build r6ph; run r6ph; gone; give
echo ROUND6-DONE
