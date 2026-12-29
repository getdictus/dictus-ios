#!/bin/bash
# left.sh NAME LABEL TAG : bar at rest, yellow (honey) then blue accent, light then dark
. $HOME/.t3/scratch/dictus-1336/work/env.sh; use $1; grp; O=$W/shots/$1/$2; mkdir -p $O; dw dictus.dictationStatus -string idle; ping statusChanged
for m in light dark; do xcrun simctl ui $UDID appearance $m; for a in honey blue; do dw dictus.accent.palette -string $a; ping accentChanged; sleep 3; shot $O/accent-$a-$m-$3.png; done; done
