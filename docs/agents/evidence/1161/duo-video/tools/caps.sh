# caps.sh <off|on>: the 16 captures' half for one state (sourced after duo.sh). Writes to $B/caps.
st=$1; C=$B/caps
GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus); sw $st
rng() { case $1 in exterieur) echo "380 678";; plie-tourne) echo "236 466 40";; ouvert-droit) echo "380 669 40";; ouvert-tourne) echo "600 951 3";; esac; }
disp() { case $1 in exterieur|plie-tourne) echo 1;; *) echo 3;; esac; }
cap() { sleep 1; xcrun simctl io $U screenshot --display=$(disp $1) $C/$1-$st-$2.png >/dev/null 2>&1
  n=$($B/tools/keyscan $C/$1-$st-$2.png 3.0 ${=$(rng $1)} | grep "^row" | grep -oE "\| [0-9]+ keys" | grep -oE "[0-9]+" | tr '\n' ' ')
  echo "$1-$st-$2: keys per row: $n"; }
is123() { $B/tools/keyscan $C/$1-$st-123.png 3.0 ${=$(rng $1)} | grep -q "| 8 keys"; }
if [ $st = on ]; then W="632 736"; T="121 854"; else W="633 691"; T="124 856"; fi
tapW() { $B/tools/hosttap $U ${=W} 669 951 2>/dev/null; sleep 2; }
tapT() { $B/tools/hosttap $U ${=T} 669 951 2>/dev/null; sleep 2; }
# Letters: a fresh keyboard in each posture.
cover; fresh; cap exterieur lettres
coverturned; fresh; cap plie-tourne lettres
upright; fresh; cap ouvert-droit lettres
turned; fresh; cap ouvert-tourne lettres
# 123 on the open panel upright, carried to the cover by the fold, then the folded device turned.
for try in 1 2 3; do
  upright; fresh; tapW; cap ouvert-droit 123; is123 ouvert-droit || continue
  H angle 0; cap exterieur 123; is123 exterieur || { echo "  fold lost 123 (try $try)"; continue; }
  H rotate landscape-left; cap plie-tourne 123; is123 plie-tourne && break; echo "  rotation lost 123 (try $try)"
done
# 123 on the open panel turned: tapped there.
for try in 1 2 3; do turned; fresh; tapT; cap ouvert-tourne 123; is123 ouvert-tourne && break; done
cover
