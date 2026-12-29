#!/bin/bash
# suite.sh <udid> <x> <y> <outdir> <YES|NO switch> [n]: the gestures, with the keyboard's trace. Switch set through the app's Debug argument.
S=$(cd "$(dirname "$0")"; pwd); export PATH=$HOME/.local/bin:$PATH; U=$1 X=$2 Y=$3 O=$4 SW=$5 N=${6:-3}; mkdir -p $O; rm -f $O/*.txt
xcrun simctl terminate $U local.trackpadhost 2>/dev/null
$S/switch.sh $U $SW || exit 1
xcrun simctl launch $U local.trackpadhost >/dev/null; sleep 3
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > $O/trace.log 2>&1 & T=$!
sleep 1.5; uptime | tee $O/uptime.txt
r() { $S/run.sh $U $X $Y 69 "$1" $2 $3 0.5 30 0.8 $N $O; }
r "slant-down 60L 30D" -60 30
if [ -n "$PHONE" ]; then SHORT=1; r "straight-down 30" 0 30; r "straight-up 30" 0 -30; r "left 60" -60 0; r "drift 80L 12D" -80 12; fi
if [ -z "$SHORT" ]; then
r "slant-down-right 60R 30D" 60 30
r "slant-up 60L 30U" -60 -30
r "straight-down 30" 0 30
r "straight-up 30" 0 -30
r "left 60" -60 0
r "right 60" 60 0
r "drift 80L 8D" -80 8
r "drift 80L 12D" -80 12
r "drift 80L 20D" -80 20
fi
kill $T; echo "moves: apple=$(grep -c pace=apple $O/trace.log) hex=$(grep -c pace=hex $O/trace.log)" | tee -a $O/carets.txt
