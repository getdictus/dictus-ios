#!/bin/zsh
# apple.sh <udid> <label>: Apple's keyboard, fresh in each posture.
S=${0:h:h}; U=$1; L=$2; OUT=$S/run/$L; mkdir -p $OUT
source $S/tools/common.sh
xcrun simctl status_bar $U override --time 09:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl spawn $U log stream --level debug --style compact --predicate 'subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
H rotate portrait; H angle 0; sleep 3
T=$(now); fresh; step 01-folded 1
H rotate landscape-left; sleep 3
T=$(now); fresh; step 09-folded-turned 1
H rotate portrait; sleep 2; H angle 180; sleep 3
T=$(now); fresh; step 06-open-upright 3
H rotate landscape-left; sleep 3
T=$(now); fresh; step 07-open-turned 3
H rotate portrait; H angle 0; sleep 3
kill $LOGPID
