#!/bin/zsh
# shot.sh name: screenshot to shots/name.png and dump the field text to the log
S=${0:h}; U=$(cat $S/udid); sleep ${WAIT:-1.5}
xcrun simctl io $U screenshot $S/shots/$1.png >/dev/null 2>&1
xcrun simctl spawn $U notifyutil -p hexprobe.dump; sleep 0.5
xcrun simctl spawn $U log show --last 3s --style compact --predicate 'subsystem == "hexprobe"' 2>/dev/null | grep "HEXPROBE dump" | tail -1 | sed 's/.*HEXPROBE dump //' | tee $S/shots/$1.txt
