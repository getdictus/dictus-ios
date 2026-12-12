#!/bin/zsh
# caps1190.sh <off|on>: one state's 8 captures (4 postures x letters/123), after #1161's caps.sh.
# off = Experiments switch dictus.keyboard.duoSplit off; on = switch on. The ☰ choice
# (dictus.keyboard.duoSplitSelected) stays « Séparé » in both, so off shows the switch alone
# keeps the keyboard joined.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1190-duo-split--9e6a5bae4d9968c3/9f4a3cd3-f78d-4cd2-8169-557b24d08b59/scratchpad
st=$1; OUT=${CAPS:-$S/caps}; mkdir -p $OUT; source $S/tools/lib.sh
setk dictus.keyboard.duoSplitSelected YES
[ $st = on ] && setk dictus.keyboard.duoSplit YES || setk dictus.keyboard.duoSplit NO
rng() { case $1 in exterieur) echo "380 678";; plie-tourne) echo "236 466 40";; ouvert-droit) echo "380 669 40";; ouvert-tourne) echo "600 951 3";; esac; }
disp() { case $1 in exterieur|plie-tourne) echo 1;; *) echo 3;; esac; }
cap() { sleep 1; xcrun simctl io $U screenshot --display=$(disp $1) $OUT/$1-$st-$2.png >/dev/null 2>&1
  n=$($S/bin/keyscan $OUT/$1-$st-$2.png 3.0 ${=$(rng $1)} | grep "^row" | grep -oE "\| [0-9]+ keys" | grep -oE "[0-9]+" | tr '\n' ' ')
  echo "$1-$st-$2: keys per row: $n"; }
rows() { $S/bin/keyscan $1 3.0 ${=$(rng $2)} | grep "^row" | grep -oE "\| [0-9]+ keys" | tr -d '\n'; }
# A 123 capture is one whose keys per row differ from the same posture's letters capture.
is123() { [ "$(rows $OUT/$1-$st-123.png $1)" != "$(rows $OUT/$1-$st-lettres.png $1)" ]; }
# The 123 key, in scene points: open upright joined (259, 632) or split (179, 632); open turned (123, 856).
if [ $st = on ]; then W=179; else W=259; fi
cover; fresh; cap exterieur lettres
coverturned; fresh; cap plie-tourne lettres
upright; fresh; cap ouvert-droit lettres
turned; fresh; cap ouvert-tourne lettres
# 123 tapped on the open panel upright, carried to the cover by the fold, then the folded phone turned.
for try in 1 2 3; do
  upright; fresh; TW $W 632; cap ouvert-droit 123; is123 ouvert-droit || continue
  H angle 0; cap exterieur 123; is123 exterieur || { echo "  fold lost 123 (try $try)"; continue; }
  H rotate landscape-left; cap plie-tourne 123; is123 plie-tourne && break; echo "  rotation lost 123 (try $try)"
done
# 123 on the open panel turned: tapped there.
for try in 1 2 3; do turned; fresh; TT 123 856; cap ouvert-tourne 123; is123 ouvert-tourne && break; done
cover
