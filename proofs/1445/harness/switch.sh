#!/bin/bash
# switch.sh <udid> <YES|NO>: stores the switch through the app's Debug argument and waits until it is stored.
G=$(xcrun simctl get_app_container $1 com.pivi.dictus groups | cut -f2); w=$([ $2 = YES ] && echo true || echo false)
xcrun simctl launch --terminate-running-process $1 com.pivi.dictus -DictusDebugTrackpadApplePace $2 >/dev/null
sleep 4 # the app must reach its launch code: a value already stored proves nothing
for i in $(seq 100); do plutil -p "$G/Library/Preferences/group.solutions.pivi.dictus.plist" | grep -q "trackpadApplePace\" => $w" && break; sleep 0.25; done
[ $i = 100 ] && { echo "switch NOT stored"; exit 1; }
xcrun simctl terminate $1 com.pivi.dictus; echo "switch $2 stored"
