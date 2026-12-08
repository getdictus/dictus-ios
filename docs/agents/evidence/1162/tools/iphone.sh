#!/bin/zsh
# iphone.sh <udid> <label> <DictusApp.app> <switch on|off>: fresh and hot, portrait and landscape, row off and on.
S=${0:h:h}; U=$1; L=$2; OUT=$S/run/$L; mkdir -p $OUT
source $S/tools/common.sh
setup $3; switches $4
for r in off on; do
  row $r
  T=$(now); fresh;                       step row$r-1-fresh-portrait
  T=$(now); N landscape;                 step row$r-2-hot-to-landscape
  T=$(now); N portrait;                  step row$r-3-hot-to-portrait
  T=$(now); fresh -orient landscape;     step row$r-4-fresh-landscape
  T=$(now); hidden;                      step row$r-5-warm-portrait-after-landscape
  T=$(now); hidden -orient landscape;    step row$r-6-warm-landscape-after-portrait
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
kill $LOGPID
