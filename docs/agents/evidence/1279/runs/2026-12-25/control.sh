#!/bin/bash
# control.sh <udid> <x> <y>: slants up and down, and straight down, from known carets.
U=$1; X=$2; Y=$3
r() { echo "$1 | $(axe describe-ui --udid $U | grep -o 'R:t [^"]*')"; }
drag() { axe drag --hold 0.7 --start-x $X --start-y $Y --end-x $((X+$2)) --end-y $((Y+$3)) --duration $4 --steps $5 --post-delay 0.3 --udid $U >/dev/null; sleep 0.7; r "$1"; }
r "start"
drag "6 left 60, up 30, slow" -60 -30 0.8 80
axe tap -x 24 -y 158 --udid $U >/dev/null; sleep 0.8; r "tap: start of line 2"
drag "7 straight down 30, slow" 0 30 0.8 80
