#!/bin/zsh
# duo-plane.sh <udid> <label> <DictusApp.app> <switch on|off>: the CodeRabbit case on #1162.
# Hot rotations open upright <-> open turned (three round trips), unfold, fold, fresh opens.
S=${0:h:h}; U=$1; L=$2; OUT=$S/run/$L; mkdir -p $OUT
source $S/tools/common.sh
setup $3; switches $4
for r in off on; do
  row $r
  H rotate portrait; H angle 0; sleep 3
  T=$(now); fresh;                    step row$r-01-folded-fresh 1
  T=$(now); H angle 180;              step row$r-02-hot-unfold-upright 3
  for i in 1 2 3; do
    T=$(now); H rotate landscape-left; step row$r-0${i}a-hot-rotate-turned 3
    T=$(now); H rotate portrait;       step row$r-0${i}b-hot-rotate-upright 3
  done
  T=$(now); H angle 0;                step row$r-04-hot-fold-cover 1
  H angle 180; sleep 3
  T=$(now); fresh;                    step row$r-05-open-upright-fresh 3
  T=$(now); H rotate landscape-left;  step row$r-06-hot-rotate-turned-after-fresh 3
  T=$(now); fresh;                    step row$r-07-open-turned-fresh 3
  T=$(now); H rotate portrait;        step row$r-08-hot-rotate-upright-after-fresh 3
  H rotate portrait; H angle 0; sleep 3
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
