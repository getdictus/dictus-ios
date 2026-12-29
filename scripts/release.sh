#!/bin/bash
# Run under heavy.sh: Release build of the app and keyboard for the simulator, unsigned.
D=/Users/pierre/.t3/scratch/dictus-1393/round5; cd /Users/pierre/.t3/worktrees/dictus/fix-1393-expired-mic-re-73e3186407f67fb0 || exit 1
[ -z "$(git status --porcelain)" ] || { echo "tree not clean"; exit 1; }
[ "$(df -k /System/Volumes/Data | awk 'END{print $4}')" -ge 31457280 ] || { echo "STOP under 30 GB"; exit 9; }
CMD=(xcodebuild build -project Dictus.xcodeproj -scheme DictusApp -configuration Release -destination "generic/platform=iOS Simulator" -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO)
{ echo "HEAD $(git rev-parse HEAD), clean tree"; echo "start $(date '+%F %T %Z')"; echo "\$ scripts/heavy.sh -- ${CMD[*]}"; } | tee $D/release.txt
"${CMD[@]}" > $D/release.log 2>&1; rc=$?
{ echo "exit $rc, end $(date '+%F %T %Z')"; echo "--- end of the log"; tail -15 $D/release.log; for b in "" /PlugIns/DictusKeyboard.appex; do plutil -p "build/DerivedData/Build/Products/Release-iphonesimulator/DictusApp.app$b/DictusBuildInfo.plist"; done; } | tee -a $D/release.txt
grep -E "error:" $D/release.log | sort -u | head; df -h /System/Volumes/Data | tail -1; exit $rc
