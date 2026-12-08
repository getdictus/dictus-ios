#!/bin/zsh
# bars.sh <udid> <dev>: for Dictus then Apple, upright then turned (fresh: reboot, turn, launch),
# KbProbe's field empty (idle bar) then mid-word ("Bonjour tout le mon", suggestions).
U=$1; DEV=$2; S=${0:A:h:h}; source $S/tools/lib.sh
OUT=$S/run/$DEV; mkdir -p $OUT
for kb in ${=KBS:-dictus apple}; do
  for o in 1 4; do
    keyboards $kb; [ $o = 4 ] && R 4
    name=$kb-$([ $o = 1 ] && echo portrait || echo landscape)
    T=$(stamp); host -text ""; shot $OUT/$name-idle.png; logs "$T" $OUT/$name-idle.log
    T=$(stamp); host;          shot $OUT/$name-midword.png; logs "$T" $OUT/$name-midword.log
    # Type one letter (row 1's third key, e) so the keyboard shows its suggestions.
    W=$(( $(sips -g pixelWidth $OUT/$name-midword.png | awk '/pixelWidth/{print $2}') / 2 )); H=$(( $(sips -g pixelHeight $OUT/$name-midword.png | awk '/pixelHeight/{print $2}') / 2 ))
    top=$(grep -oE 'endScreen=[0-9.-]+,[0-9.-]+' $OUT/$name-midword.log | tail -1 | cut -d, -f2)
    scan=$($S/bin/keyscan $OUT/$name-midword.png 2 $((top + 40)) $H 0.5 | sed -n '2,4p')
    ky=$(echo "$scan" | awk '/^row 1:/{split($4,a,"-"); print (a[1]+a[2])/2}')
    kx=$(echo "$scan" | awk '/^row 1:/{sub(",","",$12); f=$12} /widths:/{w1=$2; w2=$3; w3=$4} /gaps:/{g1=$2; g2=$3} END {print f+w1+g1+w2+g2+w3/2}')
    T=$(stamp); $S/bin/hosttap $U $kx $ky $W $H; sleep 3; shot $OUT/$name-typed.png; logs "$T" $OUT/$name-typed.log
    echo "$name typed at $kx,$ky"
    echo "$name: $(grep -oE 'KBPROBE kb Did(Show|ChangeFrame) endScreen=[^ ]+' $OUT/$name-midword.log | tail -1)"
  done
done
xcrun simctl terminate $U study.kbprobe 2>/dev/null
