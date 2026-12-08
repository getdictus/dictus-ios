#!/bin/zsh
# duo.sh <udid> <label> <DictusApp.app> <switch on|off>: every posture fresh, and hot fold / unfold / rotate.
# Displays: 1 = cover, 3 = inner panel.
S=${0:h:h}; U=$1; L=$2; OUT=$S/run/$L; mkdir -p $OUT
source $S/tools/common.sh
setup $3; switches $4
for r in off on; do
  row $r
  H rotate portrait; H angle 0; sleep 3
  T=$(now); fresh;                    step row$r-01-folded-fresh 1
  T=$(now); H angle 180;              step row$r-02-hot-unfold-upright 3
  T=$(now); H rotate landscape-left;  step row$r-03-hot-rotate-turned 3
  T=$(now); H rotate portrait;        step row$r-04-hot-rotate-upright 3
  T=$(now); H angle 0;                step row$r-05-hot-fold-cover 1
  H angle 180; sleep 3
  T=$(now); fresh;                    step row$r-06-open-upright-fresh 3
  H rotate landscape-left; sleep 3
  T=$(now); fresh;                    step row$r-07-open-turned-fresh 3
  T=$(now); H angle 0;                step row$r-08-hot-fold-from-turned 1
  T=$(now); fresh;                    step row$r-09-folded-turned-fresh 1
  T=$(now); H angle 180;              step row$r-10-hot-unfold-from-folded-turned 3
  # The switch flipped while the keyboard is hidden, then shown again in the same posture.
  if [ $4 = on ]; then
    T=$(now); switches off; hidden;   step row$r-11-open-turned-switch-off 3
    T=$(now); switches on; hidden;    step row$r-12-open-turned-switch-on 3
  fi
  H rotate portrait; H angle 0; sleep 3
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
