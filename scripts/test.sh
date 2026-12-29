#!/bin/bash
# Run under heavy.sh: boots my simulator, runs the given test classes, shuts it down.
S=$HOME/.t3/scratch/dictus-1393; U=$(cat $S/udid); OUT=$1; shift
cd /Users/pierre/.t3/worktrees/dictus/fix-1393-expired-mic-re-73e3186407f67fb0 || exit 1
[ "$(df -g /System/Volumes/Data | awk 'END{print $4}')" -ge 30 ] || { echo "STOP under 30 GB"; exit 9; }
trap 'xcrun simctl shutdown $U' EXIT
simslim on $U --keep com.apple.remindd > $S/slim.log 2>&1
xcrun simctl bootstatus $U -b > /dev/null || exit 1
[ -n "$MIC_REVOKE" ] && xcrun simctl privacy $U revoke microphone "$MIC_REVOKE"
only=(); for t in "$@"; do only+=("-only-testing:DictusAppTests/$t"); done
xcodebuild test-without-building -project Dictus.xcodeproj -scheme DictusApp -destination "platform=iOS Simulator,id=$U" -derivedDataPath build/DerivedData -parallel-testing-enabled NO "${only[@]}" > $S/$OUT 2>&1
echo "test exit $?"; grep -E "error:|Test Case .*(passed|failed)|Executed|TEST " $S/$OUT
