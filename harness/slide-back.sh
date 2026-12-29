#!/bin/bash
# slide-back.sh <udid> <outdir> <label> <n> <return x> <y> <other x> <y>
# Holds return for 0.9 s, slides to another key, rests there 0.9 s, comes back on return and lifts. axe moves the finger
# with a new "touch --down" each time. Captured all along: the images' order is the gesture's.
export PATH=$HOME/.local/bin:$PATH
U=$1 O=$2 L=$3 N=$4 X=$5 Y=$6 A=$7 B=$8; mkdir -p "$O"
MX=$(( (X+A)/2 )) MY=$(( (Y+B)/2 )); d() { echo "touch -x $1 -y $2 --down"; }
C=$(xcrun simctl get_app_container "$U" local.returnhost data)/Documents
for i in $(seq 1 "$N"); do
  printf ab > "$C/cmd"; sleep 0.6; n=$(wc -l < "$C/events.log")
  axe batch --udid "$U" --step "$(d $X $Y)" --step "sleep 0.9" --step "$(d $MX $MY)" --step "$(d $A $B)" --step "sleep 0.9" \
    --step "$(d $MX $MY)" --step "$(d $X $Y)" --step "sleep 0.5" --step "touch -x $X -y $Y --up" >/dev/null & P=$!
  k=0; while kill -0 $P 2>/dev/null; do xcrun simctl io "$U" screenshot "$O/$L-$i-t$k.png" >/dev/null 2>&1; k=$((k+1)); done
  wait $P || echo "AXE FAILED"
  sleep 0.6
  echo "$L | pass $i | $(tail -n +$((n+1)) "$C/events.log" | cut -d' ' -f2- | tr '\n' ';') | events=$(($(wc -l < "$C/events.log")-n))"
done | tee -a "$O/results.txt"
