#!/bin/zsh
# vid1190.sh: the two #1190 videos, Experiments switch on and « Séparé » chosen.
#   video 1: the 4 postures, letters then 123 (open upright split, the others joined);
#   video 2: fold, unfold and rotations with the keyboard shown, live.
# One recording per display and step (simctl records one display), chained by compose.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1190-duo-split--9e6a5bae4d9968c3/9f4a3cd3-f78d-4cd2-8169-557b24d08b59/scratchpad
V=$S/vid; mkdir -p $V; source $S/tools/lib.sh; source $S/tools/rec1190.sh
setk dictus.keyboard.duoSplit YES; setk dictus.keyboard.duoSplitSelected YES
# hinge without lib.sh's 3 s settle, for moves filmed live.
h() { xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null; }

# Video 1
cover; fresh; rec_start $V/1a.mp4 1; sleep 2.5; rec_stop                       # extérieur, letters
# 123 tapped on the open panel (split there, so its 123 key is at 179), carried to the cover by the fold.
# Recorded once the fold has settled: a recording keeps its display's orientation at its start.
upright; fresh; TW 179 632; H angle 0; rec_start $V/1b.mp4 1; sleep 2.5; rec_stop
coverturned; fresh; rec_start $V/1c.mp4 1; sleep 2.5; rec_stop                 # plié tourné, letters
upright; fresh; TW 179 632; H angle 0; H rotate landscape-left; rec_start $V/1d.mp4 1; sleep 2.5; rec_stop  # 123 on the cover, turned
upright; fresh; rec_start $V/1e.mp4 3; sleep 2.5; TW 179 632; sleep 2.5; rec_stop  # ouvert droit, split: letters then 123
turned; fresh; rec_start $V/1f.mp4 3; sleep 2.5; TT 123 856; sleep 2.5; rec_stop   # ouvert tourné, joined: letters then 123

# Video 2: start open upright, split.
upright; fresh
rec_start $V/2a.mp4 3; sleep 2.5; rec_stop                                     # open upright: split
rec_start $V/2b.mp4 1; h angle 0; sleep 4; rec_stop                            # fold: cover, joined
rec_start $V/2c.mp4 3; h angle 180; sleep 4; rec_stop                          # unfold: split again
rec_start $V/2d.mp4 3; h rotate landscape-left; sleep 4; rec_stop              # turn: joined
rec_start $V/2e.mp4 3; h rotate portrait; sleep 4; rec_stop                    # back upright: split
rec_start $V/2f.mp4 1; h angle 0; sleep 2; h rotate landscape-left; sleep 3.5; rec_stop  # fold, then turn: joined
rec_start $V/2g.mp4 3; h angle 180; sleep 4; rec_stop                          # unfold turned: joined
rec_start $V/2h.mp4 3; h rotate portrait; sleep 4; rec_stop                    # upright: split
cover
