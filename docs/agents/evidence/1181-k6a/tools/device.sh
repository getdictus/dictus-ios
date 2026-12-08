#!/bin/zsh
# device.sh <name> <devicetype> <dev> <portraitW> <portraitH>: one simulator for this thread, slimmed,
# Dictus + KbProbe installed, Full Access granted, every capture, measured, then deleted.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1181-ipad-k6a-t-25a07f9ff14bcd06/44647589-f098-473e-b378-435cb1abbeec/scratchpad
U=$(xcrun simctl create "$1" "$2" com.apple.CoreSimulator.SimRuntime.iOS-27-2); echo "created $1 $U"
simslim on $U --keep com.apple.remindd >/dev/null 2>&1
xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl install $U $S/apps/k6a/DictusApp.app && xcrun simctl install $U $S/bin/KbProbe.app
source $S/k6a/lib.sh
export GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus); echo "group $GROUP"; fullaccess
zsh $S/k6a/run.sh $U $3 $4 $5
zsh $S/k6a/measure.sh $3
xcrun simctl shutdown $U; xcrun simctl delete $U && echo "deleted $1"
