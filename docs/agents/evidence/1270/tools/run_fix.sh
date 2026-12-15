#!/bin/bash
# The fix build (138866d0): the study's measurements with « Doigts simultanés » off, then on.
T=$(dirname "$0"); R=$T/../results
run() { python3 -I $T/study.py "$@" > "$R/$1-$2${3:+-$3}.log" 2>&1 || echo "FAIL $*"; }
export YOFF=-6.67
for state in off on; do
  python3 -I $T/ctl.py pref dictus.keyboard.simultaneousTaps $([ $state = on ] && echo 1 || echo 0)
  python3 -I $T/ctl.py reopen; python3 -I $T/ctl.py switch 'Dictus, multilingue'
  run fix-$state validation
  run fix-$state two-fingers
  run fix-$state bursts
  run fix-$state load
done
python3 -I $T/ctl.py pref dictus.keyboard.simultaneousTaps 0
date +%T
