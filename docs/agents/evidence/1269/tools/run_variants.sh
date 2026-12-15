#!/bin/bash
# Swipe off, then Adaptive touch on: bursts and borders (study.py), defaults restored.
T=$(dirname "$0"); R=$T/../results
run() { python3 -I $T/study.py "$@" > "$R/$1-$2${3:+-$3}.log" 2>&1 || echo "FAIL $*"; }
set -x
export YOFF=-6.67
python3 -I $T/ctl.py pref dictus.keyboard.swipeTyping 0; python3 -I $T/ctl.py reopen; python3 -I $T/ctl.py switch 'Dictus, multilingue'
run dictus-swipe-off bursts
run dictus-swipe-off zones borders
python3 -I $T/ctl.py pref dictus.keyboard.swipeTyping 1
python3 -I $T/ctl.py pref dictus.keyboard.adaptiveTouch 1; python3 -I $T/ctl.py reopen; python3 -I $T/ctl.py switch 'Dictus, multilingue'
run dictus-adaptive-on bursts
run dictus-adaptive-on zones borders
python3 -I $T/ctl.py pref dictus.keyboard.adaptiveTouch 0; python3 -I $T/ctl.py reopen; python3 -I $T/ctl.py switch 'Dictus, multilingue'
date +%T
