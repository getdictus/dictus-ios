#!/bin/bash
# tp.sh <udid> <x> <y> <start> <n> <outdir> <label:dx:dy>...: one.sh without relaunching the host (landscape, floating keyboard).
S=$(cd "$(dirname "$0")"; pwd); export PATH=$HOME/.local/bin:$PATH; U=$1 X=$2 Y=$3 ST=$4 N=$5 O=$6; shift 6; mkdir -p $O
xcrun simctl spawn $U log stream --level debug --predicate 'subsystem == "com.pivi.dictus" AND category == "trackpad"' > $O/trace.log 2>&1 & T=$!
sleep 1.5; uptime | tee -a $O/passes.txt; $S/run.sh $U $X $Y $ST warm -30 0 0.5 30 0.8 1 $O/raw >/dev/null
for g in "$@"; do IFS=: read l dx dy <<< "$g"; for i in $(seq $N); do a=$(grep -c "trackpad move" $O/trace.log); r=$($S/run.sh $U $X $Y $ST "$l" $dx $dy 0.5 30 0.8 1 $O/raw); sleep 0.2; b=$(grep -c "trackpad move" $O/trace.log); echo "$r| moves=$((b-a)) | pass $i"; done; done | tee -a $O/passes.txt
kill $T; echo "paces: apple=$(grep -c pace=apple $O/trace.log) hex=$(grep -c pace=hex $O/trace.log)" | tee -a $O/passes.txt
