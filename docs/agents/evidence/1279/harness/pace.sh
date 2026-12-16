#!/bin/bash
# pace.sh YES|NO <label>: sets the switch through the app's Debug argument, then plays speed and six.
U=95E1E39D-C629-442A-909F-8967403D4471; S=$(cd "$(dirname "$0")/.." && pwd)
P=$(xcrun simctl get_app_container $U com.pivi.dictus groups | awk '/group.solutions.pivi.dictus/{print $2}')/Library/Preferences/group.solutions.pivi.dictus.plist
want=$([ "$1" = YES ] && echo true || echo false)
xcrun simctl launch --terminate-running-process $U com.pivi.dictus -DictusDebugTrackpadApplePace $1 >/dev/null
for i in $(seq 1 30); do plutil -p "$P" | grep -q "trackpadApplePace\" => $want" && break; sleep 1; done
plutil -p "$P" | grep trackpadApplePace
xcrun simctl terminate $U com.pivi.dictus
SCRATCH=$S/h $S/h/run.sh testRun $S/out/probe0 study.probe.host $S/out/probe0/script.json >/dev/null
cd $S/h && SCRATCH=$S/h ./measure-host.sh $2 218 774 0 0 speed six 2>&1 | grep -E "right80|up60|g[1-6]"
