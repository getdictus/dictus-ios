#!/bin/bash
# The iPhone's order, method of proofs/1343/replay-1342.sh: DictusApp frozen while idle, one tap, thawed 0.8 s after
# the keyboard logged the tap, and the keyboard's start notification posted again while the URL is handled (late-notification.m).
# replay3.sh NAME WORKTREE
. "$(dirname "$0")/env.sh"; n=$1; cd "$2"; p=$(apppid)
from=$(($(wc -l <$LOG)+1)); bytes=$(($(wc -c <$LOG))); m=$(scripts/wait-for.sh mark $LOG)
$A record start --scope device $S/$n.mp4 | tail -1
touch $S/arm
kill -STOP $p; ( sleep 12; kill -CONT $p ) & 
$A press 357 558 >/dev/null &
scripts/wait-for.sh log $LOG 'KBD> keyboardMicTapped' --from "$m" --timeout 10
sleep 0.8; kill -CONT $p
scripts/wait-for.sh log $LOG 'KBD> statusChanged from=requested to=recording|watchdogReset' --from "$m" --timeout 20
sleep 4; $A screenshot --pixel-density 3 $S/$n.png | tail -1; $A record stop | tail -2
tail -n +$from $LOG > $S/$n.full.log
order=other; sed -n '/cold start deferred to didBecomeActive/,/coldStartRetry/p' $S/$n.full.log | grep -q 'engineDarwinStartReceived appState=1' && order=iphone
[ -f $S/arm ] && echo 'NOT posted'
result=NEITHER; grep -q 'reason=parkedStartDropped' $S/$n.full.log && result=DROPPED; grep -q 'APP> audioEngineStarted' $S/$n.full.log && result=RECORDED
echo "$n: order=$order result=$result $(grep -o 'isColdStart=.*' $S/$n.full.log | head -1) preparation=$(grep -c -E 'model preparation|prepare-only' $S/$n.full.log)" | tee -a $S/replay-results.txt
