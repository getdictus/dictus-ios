#!/bin/bash
# first-tap.sh NAME — one tap on the keyboard's mic, video from just before it, log from the tap on.
. "$(dirname "$0")/env.sh"; n=$1; cd "$2"
$A record start --scope device $S/$n.mp4 | tail -1
from=$(($(wc -l <$LOG)+1)); m=$(scripts/wait-for.sh mark $LOG)
$A press 357 558 | tail -1
scripts/wait-for.sh log $LOG 'KBD> statusChanged from=requested to=recording|preparation|watchdogReset' --from "$m" --timeout 25
sleep 4; $A screenshot --pixel-density 3 $S/$n.png | tail -1; $A record stop | tail -2
awk '/KBD> keyboardMicTapped/{b=""} {b=b $0 "\n"} END{printf "%s",b}' $LOG > $S/$n.full.log
grep -E 'keyboardMicTapped|coldStart|dictationStarted|dictationDeferred|dictationFailed|audioEngineStarted|audioSessionConfigured|requestedInputWait|microphoneLive|statusChanged|overlayShown|engineStateSnapshot|engineDarwin|warmState|reparation|prepare|markRequested|action=startRecording|modelLoad|appWhisperKitLoaded|ModelWarmth|watchdog|ModelRecovery' $S/$n.full.log | cut -c1-330
echo "preparation lines: $(grep -c -i -E 'model preparation|prepare-only|preparationScreen' $S/$n.full.log)"; echo app=$(apppid); tail -2 $S/watch/watch.txt
