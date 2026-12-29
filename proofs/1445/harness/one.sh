#!/bin/bash
# one.sh <udid> <x> <y> <outdir> <-|YES|NO> <field YES|NO> <start> <n> <gesture>...: launches the host, plays each gesture n times.
# gesture = label:dx:dy. "-" is Apple's keyboard (no switch, no trace). Counts the keyboard's trace moves for every pass.
S=$(cd "$(dirname "$0")"; pwd); export PATH=$HOME/.local/bin:$PATH; U=$1 X=$2 Y=$3 O=$4 SW=$5 F=$6 ST=$7 N=$8; shift 8; mkdir -p $O
xcrun simctl terminate $U local.trackpadhost 2>/dev/null; [ $SW = - ] || $S/switch.sh $U $SW || exit 1
xcrun simctl launch $U local.trackpadhost -field $F >/dev/null; sleep 3
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > $O/trace.log 2>&1 & T=$!
sleep 1.5; uptime | tee -a $O/uptime.txt
# A first drag that does not count: right after an install it does not start the trackpad (#1404).
$S/run.sh $U $X $Y $ST warm -30 0 0.5 30 0.8 1 $O | tee $O/warm.txt >/dev/null
for g in "$@"; do IFS=: read l dx dy <<< "$g"
 for i in $(seq $N); do a=$(grep -c "trackpad move" $O/trace.log); r=$($S/run.sh $U $X $Y $ST "$l" $dx $dy 0.5 30 0.8 1 $O/raw); sleep 0.2; b=$(grep -c "trackpad move" $O/trace.log); echo "$r| moves=$((b-a)) | pass $i"; done; done | sed 's/line=1 col=[0-9]* //g' | tee -a $O/passes.txt
kill $T; echo "paces: apple=$(grep -c pace=apple $O/trace.log) hex=$(grep -c pace=hex $O/trace.log)" | tee -a $O/passes.txt
