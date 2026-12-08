#!/bin/zsh
# run.sh <udid> <dev> <portraitW> <portraitH> [sets]: for each set (dictus-on, dictus-off, apple) and
# each pose (portrait, landscape), a fresh keyboard (reboot), KbProbe's field empty: the idle bar;
# then "bonj" typed: the suggestions. Screenshots, logs and key scans into k6a/out/<dev>/.
U=$1; DEV=$2; PW=$3; PH=$4
source /private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1181-ipad-k6a-t-25a07f9ff14bcd06/44647589-f098-473e-b378-435cb1abbeec/scratchpad/k6a/lib.sh
GROUP=${GROUP:-$(xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus)}
OUT=$S/k6a/out/$DEV; mkdir -p $OUT
for set in ${=5:-dictus-on dictus-off apple}; do
  kb=${set%%-*}; sw=${set#*-}; [ $kb = apple ] && sw=off
  for o in 1 4; do
    pose=$([ $o = 1 ] && echo portrait || echo landscape)
    name=$set-$pose
    fresh $kb $sw $o
    T=$(stamp); host -text ""; shot $OUT/$name-idle.png; logs "$T" $OUT/$name-idle.log
    top=$(grep -oE 'KBPROBE kb Did(Show|ChangeFrame) endScreen=[0-9.-]+,[0-9.-]+' $OUT/$name-idle.log | tail -1 | cut -d, -f2)
    H=$([ $o = 1 ] && echo $PH || echo $PW)
    $B/keyscan $OUT/$name-idle.png ${SCALE:-2} $((top + ${SCANOFF:-40})) $H 0.5 > $OUT/$name-idle.keys
    # b o n j: row 3 index 5, row 1 index 8, row 3 index 6, row 2 index 6 (Dictus and Apple alike)
    for rk in "3 5" "1 8" "3 6" "2 6"; do
      read x y < <(python3 -I $S/k6a/keypos.py $OUT/$name-idle.keys ${=rk})
      if [ $o = 1 ]; then $B/hosttap $U $x $y $PW $PH; else $B/hosttap $U $y $(( PH - x )) $PW $PH; fi
      sleep 0.8
    done
    sleep 3
    T2=$(stamp); shot $OUT/$name-typed.png; logs "$T" $OUT/$name-typed.log
    echo "$name top=$top"
  done
done
