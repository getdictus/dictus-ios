#!/bin/bash
# rouge-vert.sh <commit> <name>: builds the tests at <commit> in src/ and runs the #1475 test
S=<scratch>; cd $S/src; U=$(cat $S/udid)
git fetch -q origin fix/1475-key-shadow-touch && git checkout -q --detach $1 || exit 1; git log -1 --oneline; git status --short
xcodebuild test -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,id=$U" -derivedDataPath $S/DD -parallel-testing-enabled NO -only-testing:DictusAppTests/KeyGridWidthTests > $S/logs/test-$2.log 2>&1; r=$?
grep -E "swift:[0-9]+: error:|Executed|TEST (FAILED|SUCCEEDED)|BUILD FAILED" $S/logs/test-$2.log | head -20; echo "TEST $2 exit $r $(date +%T)"
