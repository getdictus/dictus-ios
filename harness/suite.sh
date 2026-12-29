#!/bin/bash
# suite.sh <udid> <outdir> <return x> <y> <letter x> <y> <space x> <y> <far x> <y>: every #1437 gesture, tapped and held, 3 passes each.
S=$(cd "$(dirname "$0")"; pwd); U=$1 O=$2 X=$3 Y=$4; g() { "$S/gesture.sh" "$U" "$O" "$@"; }; uptime | tee "$O/uptime.txt"
g tap 3 $X $Y 0.08
g hold 3 $X $Y 0.7
g long 3 $X $Y 2.5
for p in "letter $5 $6" "space $7 $8" "far $9 ${10}"; do set -- $p
  g tap-slide-$1 3 $X $Y 0.08 $2 $3
  g hold-slide-$1 3 $X $Y 0.7 $2 $3
done
