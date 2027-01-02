#!/bin/bash
# run.sh <name> : plays plans/<name>.txt with hid/hid; logs into runs/<name>/ . MODE and MS: red controls.
S=<scratch>; U=$(cat $S/udid); N=$1; O=$S/runs/$N; mkdir -p $O
G=$(cat $S/group); : > "$G/s614.tsv"; : > $O/host.tsv
xcrun simctl terminate $U dev.s614.host 2>/dev/null
P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"
xcrun simctl spawn $U defaults write "$P" study614.mode -int ${MODE:-0}; xcrun simctl spawn $U defaults write "$P" study614.ms -int ${MS:-0}
SIMCTL_CHILD_S614_LOG=$O/host.tsv SIMCTL_CHILD_S614_NOCORR=${NOCORR:-0} SIMCTL_CHILD_S614_LATE=${LATE:-0} xcrun simctl launch $U dev.s614.host >/dev/null; sleep 1
caffeinate -i xcrun simctl spawn $U $S/hid/hid $S/plans/$N.txt $O/runner.tsv $S/stop; echo "RUN $N exit $? $(date +%T)"; sleep 1
cp "$G/s614.tsv" $O/keyboard.tsv
