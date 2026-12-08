#!/bin/zsh
# cmp.sh <reference.png> <candidate.png> <home|keyboard|full>
# Counts the pixels that differ (ImageMagick AE, fuzz 0) in the compared region:
#   home: everything below the status bar (y >= 186 px, i.e. 62 pt);
#   keyboard: the keyboard area (y >= 1560 px, i.e. 520 pt), the host above it varies;
#   full: the whole frame below the status bar.
# home also masks the "Balayez pour l'historique" chevron (x 560-645, y 2230-2275 px), which
# bobs: two captures of the same develop build differ there by 242 pixels.
ref=$1; cand=$2; region=$3
case $region in
  keyboard) crop="1206x1062+0+1560" ;;
  *) crop="1206x2436+0+186" ;;
esac
mask=()
[ "$region" = home ] && mask=(-fill black -draw "rectangle 560,2230 645,2275")
# paywall masks its glass close button (x 0-280, y 186-455 px), which still settles when
# the capture is taken: two captures of the same develop build differ only there.
[ "$region" = paywall ] && mask=(-fill black -draw "rectangle 0,186 280,455")
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cmp.XXXXXX")
magick "$ref" $mask -crop $crop +repage "$tmp/a.png"
magick "$cand" $mask -crop $crop +repage "$tmp/b.png"
n=$(magick compare -metric AE "$tmp/a.png" "$tmp/b.png" null: 2>&1)
rm "$tmp/a.png" "$tmp/b.png"; rmdir "$tmp"
echo "$region $(basename $ref) vs $(basename $cand): $n differing pixels (crop $crop)"
