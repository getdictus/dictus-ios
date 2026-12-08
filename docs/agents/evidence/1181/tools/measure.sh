#!/bin/zsh
# measure.sh <dev>: bars and keys of every capture of run/<dev>, into run/<dev>/measure.txt.
# Keyboard top = the host's last keyboard frame (endScreen). Bands, in points from that top:
#   Apple:  its bar, top+4 to 3 pt above the first key row;
#   Dictus: iPadOS's shortcut bar, top+4 to top+53; Dictus's toolbar, top+55 to top+107 (52 pt).
# Keys: keyscan from the first row to the screen's bottom, background read 0.5 pt in; the bottom
# row again with the background read 3.5 pt in, inside the keyboard's rounded corner.
S=${0:A:h:h}; OUT=$S/run/$1; B=$S/bin
{
for png in $OUT/*-idle.png $OUT/*-midword.png $OUT/*-typed.png; do
  log=${png%.png}.log
  # A typed capture has no new keyboard frame: the frame is the mid-word capture's, same pose.
  grep -q 'endScreen=' $log || log=${${png%.png}/-typed/-midword}.log
  top=$(grep -oE 'KBPROBE kb Did(Show|ChangeFrame) endScreen=[0-9.-]+,[0-9.-]+,[0-9]+x[0-9]+' $log | tail -1 | sed -E 's/.*endScreen=[0-9.-]+,([0-9.-]+),([0-9]+)x([0-9]+)/\1 \2 \3/')
  set -- ${=top}; y=$1; kw=$2; kh=$3
  W=$(( $(sips -g pixelWidth $png | awk '/pixelWidth/{print $2}') / 2 )); H=$(( $(sips -g pixelHeight $png | awk '/pixelHeight/{print $2}') / 2 ))
  echo "### ${png:t}: screen ${W}x${H} pt, keyboard top $y, frame ${kw}x${kh}"
  keys=$($B/keyscan $png 2 $((y + 40)) $H 0.5)
  rowtop=$(echo "$keys" | awk '/^row 1:/{print $4; exit}' | cut -d- -f1)
  if [[ ${png:t} == apple-* ]]; then
    echo "-- Apple bar (y $((y + 4)) to $((rowtop - 3)))"; $B/barscan $png 2 $((y + 4)) $((rowtop - 3)) 18 6 3 $((W - 3)) | sed 1d
  else
    echo "-- iPadOS shortcut bar (y $((y + 4)) to $((y + 53)))"; $B/barscan $png 2 $((y + 4)) $((y + 53)) 18 6 3 $((W - 3)) | sed 1d
    echo "-- Dictus toolbar (y $((y + 55)) to $((y + 107)))"; $B/barscan $png 2 $((y + 55)) $((y + 107)) 14 3 2 $((W - 2)) | sed 1d
  fi
  echo "-- keys (background 0.5 pt in)"; echo "$keys" | sed 1d
  last=$(echo "$keys" | awk '/^row [0-9]+:/ && $6+0 > 40 {t=$4} END {print t}' | cut -d- -f1)
  echo "-- bottom row (background 3.5 pt in, from y $((last - 4)))"; $B/keyscan $png 2 $((last - 4)) $H 3.5 | sed 1d | head -3
done
} > $OUT/measure.txt
echo "wrote $OUT/measure.txt ($(wc -l < $OUT/measure.txt) lines)"
