#!/bin/bash
# gesture.sh <udid> <outdir> <label> <n> <x> <y> <hold s> [<end x> <end y>]
# Sets the text to "ab", holds (x,y) for <hold> s, slides to the end point if one is given, lifts, and prints what
# the host received. Holds of 0.6 s or more are captured before the lift, and again after it.
export PATH=$HOME/.local/bin:$PATH
U=$1 O=$2 L=$3 N=$4 X=$5 Y=$6 H=$7 EX=${8:-} EY=${9:-}; mkdir -p "$O"
C=$(xcrun simctl get_app_container "$U" local.returnhost data)/Documents
for i in $(seq 1 "$N"); do
  printf ab > "$C/cmd"; sleep 0.6; n=$(wc -l < "$C/events.log")
  if [ -n "$EX" ]; then
    axe drag --hold "$H" --start-x "$X" --start-y "$Y" --end-x "$EX" --end-y "$EY" --duration ${DUR:-0.4} --steps 20 --udid "$U" >/dev/null & A=$!
  else
    axe batch --udid "$U" --step "touch -x $X -y $Y --down" --step "sleep $H" --step "touch -x $X -y $Y --up" >/dev/null & A=$!
  fi
  if [ "$(echo "$H >= 0.6" | bc)" = 1 ]; then
    k=0; while kill -0 $A 2>/dev/null; do xcrun simctl io "$U" screenshot "$O/$L-$i-t$k.png" >/dev/null 2>&1; k=$((k+1)); done
  fi
  wait $A || echo "AXE FAILED"
  sleep 0.6
  echo "$L | pass $i | hold ${H}s | $(tail -n +$((n+1)) "$C/events.log" | cut -d' ' -f2- | tr '\n' ';') | events=$(($(wc -l < "$C/events.log")-n))"
done | tee -a "$O/results.txt"
