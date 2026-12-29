#!/bin/bash
# run.sh <udid> <x> <y> <start offset> <label> <dx> <dy> <duration> <steps> <hold> <n> <outdir>
# Sets the caret, drags from the space bar at (x,y), prints the caret before and after.
U=$1 X=$2 Y=$3 START=$4 L=$5 DX=$6 DY=$7 DUR=$8 ST=$9 HOLD=${10} N=${11} O=${12}
C=$(xcrun simctl get_app_container $U local.trackpadhost data)/Documents; mkdir -p "$O"
for i in $(seq 1 $N); do
  echo $START > $C/cmd; sleep 0.4
  B=$(tail -1 $C/carets.log); n=$(wc -l < $C/carets.log)
  axe drag --hold $HOLD --start-x $X --start-y $Y --end-x $(echo "$X+($DX)"|bc) --end-y $(echo "$Y+($DY)"|bc) --duration $DUR --steps $ST --post-delay 0.05 --udid $U >/dev/null || echo "AXE FAILED"
  sleep 0.35
  A=$(tail -1 $C/carets.log); W=$(tail -n +$((n+1)) $C/carets.log | awk '{split($3,a,"+"); printf "%s ",a[1]}')
  echo "$L #$i | before: $(echo $B|cut -d' ' -f3-5) | after: $(echo $A|cut -d' ' -f3-6) | path: $W"
done | tee -a "$O/carets.txt"
