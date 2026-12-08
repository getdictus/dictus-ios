#!/bin/zsh
# scan.sh <run dir>: keyscan every screenshot from 35 % of its height down; writes keyscan.txt
D=$1; S=${0:h:h}; : > $D/keyscan.txt
for f in $D/*.png(N); do
  h=$(sips -g pixelHeight $f | awk '/pixelHeight/ {print $2}')
  hp=$(( h / 3.0 )); top=$(( hp * 0.35 ))
  echo "## ${f:t:r}" >> $D/keyscan.txt
  $S/bin/keyscan $f 3 $top $hp | tail -n +2 >> $D/keyscan.txt
done
