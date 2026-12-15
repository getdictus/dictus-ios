#!/bin/bash
# Same protocol as Apple on Dictus develop, then the swipe-off and adaptive-on variants.
T=$(dirname "$0"); R=$T/../results
run() { python3 -I $T/study.py "$@" > "$R/$1-$2${3:+-$3}.log" 2>&1 || echo "FAIL $*"; }
set -x
export YOFF=-6.67  # Dictus draws its keys 6.7 pt higher (study.py)
[ "$(python3 -I $T/ctl.py switch 'Dictus, multilingue')" = dictus ] || { echo "FAIL switch"; exit 1; }
xcrun simctl io $(cat $T/../udid) screenshot $T/../shots/dictus-run.png
run dictus-develop validation
run dictus-develop two-fingers
run dictus-develop bursts
for z in borders rows top bottom edges; do run dictus-develop zones $z; done
run dictus-develop load
date +%T
