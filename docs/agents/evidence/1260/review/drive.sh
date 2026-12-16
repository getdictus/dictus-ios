#!/bin/zsh
# usage: drive.sh <testMethod> <label> "<offset1> <offset2> ..."  (screenshot offsets in seconds after END)
set -u
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-fix-532-refused-inserti-26182bd17e7d989b/8ffa00cf-12c6-4335-b699-523384a5d5d7/scratchpad
UDID=$(cat $S/udid); METHOD=$1; LABEL=$2; OFFSETS=(${=3})
LOG=$S/proof-$LABEL.log; : > $LOG
cd /Users/pierre/.t3/worktrees/dictus/fix-532-refused-inserti-26182bd17e7d989b
xcodebuild test-without-building -project Dictus.xcodeproj -scheme DictusApp -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath build/DerivedData \
  -only-testing:DictusAppTests/Proof532Tests/$METHOD -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 120 -maximum-test-execution-time-allowance 180 > $LOG 2>&1 &
XPID=$!
until grep -q "PROOF532 GO-BACKGROUND" $LOG; do sleep 0.2; kill -0 $XPID 2>/dev/null || { echo "xcodebuild ended early"; exit 1; }; done
xcrun simctl io $UDID recordVideo --codec=h264 --force $S/proof2/$LABEL.mp4 > /dev/null 2>&1 &
VPID=$!
sleep 0.5
xcrun simctl launch $UDID com.apple.Preferences > /dev/null
if grep -q "testProofRefusedLocked" <<< "$METHOD"; then
  until grep -q "PROOF532 LOCK" $LOG; do sleep 0.1; done
  /Users/pierre/.local/bin/axe button lock --udid $UDID > /dev/null 2>&1 && echo "locked"
fi
until grep -q "PROOF532 END" $LOG; do sleep 0.1; done
T0=$(perl -MTime::HiRes=time -e 'print time')
for off in $OFFSETS; do
  while :; do now=$(perl -MTime::HiRes=time -e 'print time'); (( now - T0 >= off )) && break; sleep 0.05; done
  xcrun simctl io $UDID screenshot $S/proof2/$LABEL-t${off}s.png > /dev/null 2>&1 && echo "shot $LABEL-t${off}s"
done
until grep -q "PROOF532 DONE" $LOG; do sleep 0.2; kill -0 $XPID 2>/dev/null || break; done
sleep 0.5; kill -INT $VPID; wait $VPID 2>/dev/null
wait $XPID; echo "xcodebuild exit=$?"
grep -E "PROOF532|Test Case|\*\* " $LOG | sed 's/^.*PROOF532/PROOF532/'
