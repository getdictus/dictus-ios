#!/bin/zsh
# duo-poses.sh <udid> <label>: the current keyboard (first in the list) in KbProbe on the iPhone Duo,
# open upright, then partially folded (165, 150, 120, 90, 60), folded, open again, turned, folded turned.
# Displays: 1 = cover, 3 = inner panel. One screenshot of the panel in use per pose; one log for the run.
U=$1; L=$2; S=${0:A:h:h}; source $S/tools/lib.sh; OUT=$S/run/duo/$L; mkdir -p $OUT
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep ${HW:-5}; }
P() { echo "$(stamp) POSE $1" >> $OUT/poses.txt; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1; }
T0=$(stamp); : > $OUT/poses.txt
H rotate portrait; H angle 180
host
P 01-open-180 3
for a in 165 150 120 90 60; do H angle $a; P 02-partial-$a 3; done
H angle 180; P 03-open-again-180 3
H angle 0;   P 04-folded-0 1
H angle 180; P 05-unfolded-180 3
H rotate landscape-left; P 06-open-turned-180 3
H angle 120; P 07-open-turned-partial-120 3
H angle 180; H angle 0; P 08-folded-turned-0 1
H angle 180; H rotate portrait; P 09-back-open-upright-180 3
logs "$T0" $OUT/run.log
xcrun simctl terminate $U study.kbprobe 2>/dev/null
