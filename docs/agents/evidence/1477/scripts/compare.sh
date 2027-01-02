#!/bin/bash
# compare.sh <tag before> <tag after>: pixels that differ in the three captures, whole screen and keyboard area (from y=520 pt at 3x)
cd <scratch>/runs
for c in cap-j cap-n-accents cap-e-accents; do for g in 1206x2622+0+0 1206x1062+0+1560; do
magick $1-$c/$c.png -crop $g +repage /tmp/claude-501/a.png; magick $2-$c/$c.png -crop $g +repage /tmp/claude-501/b.png
echo "$c $g AE=$(magick compare -metric AE /tmp/claude-501/a.png /tmp/claude-501/b.png null: 2>&1) PAE=$(magick compare -metric PAE /tmp/claude-501/a.png /tmp/claude-501/b.png null: 2>&1)"; done; done
