#!/bin/zsh
# type.sh "text": taps each character on an iPhone 17 QWERTY keyboard (letters and space) with hosttap.
S=${0:h}; U=$(cat $S/udid)
# Row centres in the 368x800 screenshot space: Dictus (default) or Apple (KB=apple).
if [[ $KB == apple ]]; then R=(566 616 665 714); else R=(562 610 659 709); fi
typeset -A KX KY
i=0; for c in q w e r t y u i o p; do KX[$c]=$((20 + i*36.3)); KY[$c]=$R[1]; i=$((i+1)); done
i=0; for c in a s d f g h j k l; do KX[$c]=$((38 + i*36.4)); KY[$c]=$R[2]; i=$((i+1)); done
i=0; for c in z x c v b n m; do KX[$c]=$((75 + i*36.2)); KY[$c]=$R[3]; i=$((i+1)); done
KX[_]=185; KY[_]=$R[4]
for ((n=1; n<=${#1}; n++)); do
  c=${1[n]}; [[ $c == " " ]] && c=_
  X=$(echo "${KX[$c]}*402/368" | bc -l); Y=$(echo "${KY[$c]}*874/800" | bc -l)
  $S/bin/hosttap-orig $U $X $Y 402 874 1 120
  sleep ${GAP:-0.45}
done
