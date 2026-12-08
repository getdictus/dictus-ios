#!/bin/zsh
# measure.sh <dev>: barscan of every capture in k6a/out/<dev>/ into measure.txt.
# Keyboard top = the host's last keyboard frame (endScreen) in the capture's log. Bands, from that top:
#   Dictus: its toolbar, top+55 to top+107 (52 pt, under iPadOS's 55 pt shortcut bar);
#   Apple:  its bar, top+4 to 3 pt above its first key row.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1181-ipad-k6a-t-25a07f9ff14bcd06/44647589-f098-473e-b378-435cb1abbeec/scratchpad
B=$S/bin; OUT=$S/k6a/out/$1
{
for png in $OUT/*-idle.png $OUT/*-typed.png; do
  log=${png%-*}-idle.log
  top=$(grep -oE 'KBPROBE kb Did(Show|ChangeFrame) endScreen=[0-9.-]+,[0-9.-]+,[0-9]+x[0-9]+' $log | tail -1 | sed -E 's/.*endScreen=[0-9.-]+,([0-9.-]+),([0-9]+)x([0-9]+)/\1 \2 \3/')
  set -- ${=top}; y=$1; kw=$2; kh=$3
  W=$(( $(sips -g pixelWidth $png | awk '/pixelWidth/{print $2}') / 2 )); H=$(( $(sips -g pixelHeight $png | awk '/pixelHeight/{print $2}') / 2 ))
  echo "### ${png:t}: screen ${W}x${H} pt, keyboard top $y, frame ${kw}x${kh}"
  if [[ ${png:t} == apple-* ]]; then
    rowtop=$($B/keyscan $png 2 $((y + 40)) $H 0.5 | awk '/^row 1:/{print $4; exit}' | cut -d- -f1)
    echo "-- Apple bar (y $((y + 4)) to $((rowtop - 3)))"; $B/barscan $png 2 $((y + 4)) $((rowtop - 3)) 18 6 3 $((W - 3)) | sed 1d
  else
    echo "-- Dictus toolbar (y $((y + 55)) to $((y + 107)))"; $B/barscan $png 2 $((y + 55)) $((y + 107)) 14 3 2 $((W - 2)) | sed 1d
  fi
  echo "-- first key row"; $B/keyscan $png 2 $((y + 40)) $H 0.5 | sed -n '2,4p'
done
} > $OUT/measure.txt
echo "wrote $OUT/measure.txt"
