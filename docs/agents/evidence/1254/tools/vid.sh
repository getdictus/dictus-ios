#!/bin/zsh
# vid.sh: the #1190 no-switch video. No Experiments switch exists; the ☰ choice starts at
# its default (joined, key absent), « Séparé » then « Joint » are chosen in the panel.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1190-duo-split--24158f5d2de18d60/ae530900-40f2-4f38-b063-4a814f4f8c78/scratchpad
V=$S/vid; mkdir -p $V; source $S/tools/lib.sh; source $S/tools/rec1190.sh
h() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }
xcrun simctl terminate $U com.pivi.dictus 2>/dev/null
xcrun simctl spawn $U defaults delete "$(GROUPDIR)/Library/Preferences/group.solutions.pivi.dictus" dictus.keyboard.duoSplitSelected 2>/dev/null
upright; fresh
# 1. Open upright, joined by default; ☰ › Séparé › ✕: split.
rec_start $V/a.mp4 3; sleep 2; ALONG 115 458 0.8; sleep 1.5; AT 832 504; sleep 1.5; echo "after Séparé: $(getk dictus.keyboard.duoSplitSelected)" ; AT 115 458; sleep 2; rec_stop
# 2. Fold: cover, joined.
rec_start $V/b.mp4 1; h angle 0; sleep 4; rec_stop
# 3. Folded, turned: joined.
rec_start $V/c.mp4 1; h rotate landscape-left; sleep 4; rec_stop
# 4. Unfold turned: open turned, joined.
rec_start $V/d.mp4 3; h angle 180; sleep 4; rec_stop
# 5. Back upright: split again; ☰ › Joint › ✕: joined.
rec_start $V/e.mp4 3; h rotate portrait; sleep 4; ALONG 115 458 0.8; sleep 1.5; AT 774 504; sleep 1.5; echo "after Joint: $(getk dictus.keyboard.duoSplitSelected)"; AT 115 458; sleep 2.5; rec_stop
