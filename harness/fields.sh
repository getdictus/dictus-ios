#!/bin/bash
# fields.sh <udid> <outdir> <return x> <y>: a search field, then a send field: return tapped, held 0.7 s, held 2.5 s.
S=$(cd "$(dirname "$0")"; pwd); U=$1 O=$2 X=$3 Y=$4
for m in search send; do
  xcrun simctl launch --terminate-running-process "$U" local.returnhost -mode $m >/dev/null; sleep 3
  for g in "tap 0.08" "hold 0.7"; do set -- $g; "$S/gesture.sh" "$U" "$O" $m-$1 3 $X $Y $2; done
done
"$S/gesture.sh" "$U" "$O" send-long 3 $X $Y 2.5
