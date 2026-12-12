#!/bin/zsh
# measure1232.sh <label>: the folded-and-turned keyboard frame, page x path, for #1232.
#   A: KbProbe and the keyboard launched folded and turned (fresh in the posture);
#   B: keyboard up open upright, then fold, then turn;
#   C: keyboard up folded upright (cover), then turn.
# Each run: 123 is tapped in the posture the path starts in (A: folded turned; B: open upright;
# C: folded upright), then the moves. Output: captures, kbtop, KbProbe's host frame (2 decimals)
# and the Dictus height lines, per run, in $OUT/<label>/.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-fix-1232-duo-folded-tur-22e1bfb69f1f9425/353f37e9-2c80-4cd0-8ec0-a81c1658a725/scratchpad
source $S/tools/lib.sh
L=$1; OUT=$S/measure/$L; mkdir -p $OUT
rows() { $S/bin/keyscan $1 3.0 236 466 40 | grep "^row" | grep -oE "\| [0-9]+ keys" | grep -oE "[0-9]+" | tr '\n' ' '; }
run() { # run <path> <page>
  local p=$1 pg=$2 t=$(stamp) f=$OUT/$1-$2
  case $p in
    A) coverturned; fresh; [ $pg = 123 ] && tapc 212 430 ;;
    B) upright; fresh; [ $pg = 123 ] && tapi 259 632; H angle 0; H rotate landscape-left ;;
    C) cover; fresh; [ $pg = 123 ] && tapc 88 621; H rotate landscape-left ;;
  esac
  sleep 2; xcrun simctl io $U screenshot --display=1 $f.png >/dev/null 2>&1
  logs "$t" $f.log
  local top=$($S/bin/kbtop $f.png 3.0 236)
  local host=$(grep -oE "KBPROBE kb [A-Za-z]+ endScreen=[0-9.,x-]+" $f.log | tail -1 | sed 's/KBPROBE kb //')
  local dictus=$(grep -oE "(computeKbHeight|heightRecalc_[A-Za-z]+|reloadLayout_heightRecalc|layoutProbe|viewDidLayout[A-Za-z_]*)[^\n]*(total=[0-9.]+|new=[0-9.]+|inputBounds=[0-9x]+)" $f.log | tail -1)
  echo "$p-$pg | $top | rows: $(rows $f.png)| host $host"
}
for pg in lettres 123; do for p in A B C; do run $p $pg; done; done | tee $OUT/summary.txt
cover
