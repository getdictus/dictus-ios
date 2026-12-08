#!/bin/zsh
# duo-short.sh <udid> <label>: open upright 180 -> 120 -> 180, turned 180 -> 120 -> 180, one shot each.
U=$1; L=$2; S=${0:A:h:h}; source $S/tools/lib.sh; OUT=$S/run/duo/$L; mkdir -p $OUT
H() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; sleep ${HW:-5}; }
P() { echo "$(stamp) POSE $1" >> $OUT/poses.txt; xcrun simctl io $U screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1; }
T0=$(stamp); : > $OUT/poses.txt
H rotate portrait; H angle 180; host
P 01-upright-180 3; H angle 120; P 02-upright-120 3; H angle 180; P 03-upright-180-again 3
H rotate landscape-left; P 04-turned-180 3; H angle 120; P 05-turned-120 3; H angle 180; P 06-turned-180-again 3
H rotate portrait
logs "$T0" $OUT/run.log
xcrun simctl terminate $U study.kbprobe 2>/dev/null
