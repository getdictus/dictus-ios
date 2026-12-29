#!/bin/bash
# Run under heavy.sh: resolve + build-for-testing (app, keyboard, tests), arm64 only.
S=$HOME/.t3/scratch/dictus-1393; U=$(cat $S/udid)
cd /Users/pierre/.t3/worktrees/dictus/fix-1393-expired-mic-re-73e3186407f67fb0 || exit 1
free() { df -g /System/Volumes/Data | awk 'END{print $4}'; }
echo "start $(date +%T) free $(free) GB $(uptime | sed 's/.*load/load/')"
[ "$(free)" -ge 30 ] || { echo "STOP under 30 GB"; exit 9; }
if [ ! -d build/DerivedData/SourcePackages/checkouts ]; then
xcodebuild -resolvePackageDependencies -project Dictus.xcodeproj -scheme DictusApp -derivedDataPath build/DerivedData > $S/resolve.log 2>&1 || { echo "resolve FAILED"; exit 1; }
fi
xcodebuild build-for-testing -project Dictus.xcodeproj -scheme DictusApp -configuration Debug -destination "platform=iOS Simulator,id=$U" ARCHS=arm64 -derivedDataPath build/DerivedData > $S/build.log 2>&1
rc=$?; echo "build exit $rc $(date +%T) free $(free) GB"; exit $rc
