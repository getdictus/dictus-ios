#!/bin/zsh
# Retake of segment e: the first take's recording ended before the ✕ redraw was written.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1190-duo-split--24158f5d2de18d60/ae530900-40f2-4f38-b063-4a814f4f8c78/scratchpad
V=$S/vid; source $S/tools/lib.sh; source $S/tools/rec1190.sh
h() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }
# Same state as the end of segment d: open turned, « Séparé » chosen (written as the pill does).
setk dictus.keyboard.duoSplitSelected YES; turned; fresh
rec_start $V/e.mp4 3; h rotate portrait; sleep 4; ALONG 115 458 0.8; sleep 1.5; AT 774 504; sleep 1.5; echo "after Joint: $(getk dictus.keyboard.duoSplitSelected)"; AT 115 458; sleep 3; AT 600 150; sleep 2; rec_stop
