#!/bin/zsh
# scan.sh <dir>: keyscan every capture, from the keyboard's top (host's last endScreen) to the bottom.
S=${0:h:h}
for png in $1/*.png; do
  log=${png%.png}.log
  top=$(grep -oE 'endScreen=[0-9.-]+,[0-9.-]+,[0-9]+x[0-9]+' $log | tail -1 | sed -E 's/endScreen=[0-9.-]+,([0-9.-]+),([0-9]+)x([0-9]+)/\1/')
  w=$(sips -g pixelWidth $png | awk '/pixelWidth/{print $2}'); h=$(sips -g pixelHeight $png | awk '/pixelHeight/{print $2}')
  echo "### ${png:t} (${w}x${h} px, keyboard top ${top} pt)"
  $S/bin/keyscan $png 2 $top $((h / 2)) | sed 1d
done
