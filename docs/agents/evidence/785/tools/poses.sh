#!/bin/zsh
# poses.sh <label>: fresh keyboard appearance in each pose; screenshot + log slice per pose.
S=${0:h:h}; UDID=$(cat $S/udid); L=$1; OUT=$S/run/$L; mkdir -p $OUT
H() { xcrun simctl spawn $UDID $S/hinge/hinge "$@"; }
pose() { # name display
  T=$(date +%H:%M:%S); $S/run/fresh.sh $L-$1; sleep 2
  xcrun simctl io $UDID screenshot --display=$2 $OUT/$1.png >/dev/null 2>&1
  $S/run/show.sh $T > $OUT/$1.log
  echo "$1: $(grep -c . $OUT/$1.log) lines"
}
H rotate portrait; H angle 0; sleep 3;            pose folded 1
H rotate landscape-left; sleep 3;                 pose folded-turned 1
H rotate portrait; sleep 2; H angle 180; sleep 3; pose open-upright 3
H rotate landscape-left; sleep 3;                 pose open-turned 3
H rotate portrait; sleep 2; H angle 120; sleep 3; pose half-open 3
H angle 0; sleep 2
