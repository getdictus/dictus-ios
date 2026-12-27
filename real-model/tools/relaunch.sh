#!/bin/bash
# relaunch.sh WORKTREE — insert the running dictation, restart DictusApp, one priming dictation left running in Safari
. "$(dirname "$0")/env.sh"; cd "$1"
$A open com.apple.mobilesafari >/dev/null; sleep 3; m=$(scripts/wait-for.sh mark $LOG); $A press 357 558 >/dev/null; scripts/wait-for.sh log $LOG 'outcome=inserted' --from "$m" --timeout 30
m=$(scripts/wait-for.sh mark $LOG); $A open com.pivi.dictus --relaunch --launch-args -DictusDebugInjectAudio --launch-args $S/clip.wav | tail -1
scripts/wait-for.sh log $LOG 'idleReleaseArmed' --from "$m" --timeout 60; p=$(apppid); echo app=$p libs=$(vmmap $p 2>/dev/null | grep -c -E "__TEXT.*(synthetic-input|late-notif)")
$A open com.apple.mobilesafari >/dev/null; sleep 3; m=$(scripts/wait-for.sh mark $LOG); $A press 357 558 >/dev/null
scripts/wait-for.sh log $LOG 'KBD> statusChanged from=requested to=recording' --from "$m" --timeout 25; sleep 3
