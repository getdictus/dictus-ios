#!/bin/bash
# again.sh KIND NAME WORKTREE — end the running dictation, wait for the idle release, then run KIND.sh
. "$(dirname "$0")/env.sh"; cd "$3"
$A open com.apple.mobilesafari >/dev/null; sleep 3; m=$(scripts/wait-for.sh mark $LOG); $A press 357 558 >/dev/null
scripts/wait-for.sh log $LOG 'outcome=inserted' --from "$m" --timeout 30 || exit 1
scripts/wait-for.sh log $LOG 'warmStateReleased .*reason=idleTimeout' --from "$m" --timeout 900 || exit 1
sleep 2; exec $S/$1.sh $2 "$3"
