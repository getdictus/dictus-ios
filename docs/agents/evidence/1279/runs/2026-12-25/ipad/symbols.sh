#!/bin/bash
# symbols.sh <udid> <outdir>: iPad mini upright, docked, French AZERTY: the two-symbol key and
# the symbol held on « - » (#1354), with what each gesture wrote in ProbeHost.
U=$1; O=$2; mkdir -p "$O"
r() { echo "$1 | $(axe describe-ui --udid $U | grep -o 'R:t [^"]*')"; }
xcrun simctl io $U recordVideo --codec=h264 --force "$O/symbols.mp4" >/dev/null 2>&1 & V=$!
sleep 2
{
r "start"
axe tap -x 558 -y 1012 --udid $U >/dev/null; sleep 0.8; r "tap on « , »"
axe drag --start-x 558 --start-y 1000 --end-x 558 --end-y 1040 --duration 0.25 --steps 20 --udid $U >/dev/null; sleep 0.8; r "flick 40 pt down on « , »"
axe tap -x 102 -y 1077 --udid $U >/dev/null; sleep 1
axe tap -x 568 -y 948 --udid $U >/dev/null; sleep 0.8; r "tap on « - » (.?123)"
( sleep 1.3; xcrun simctl io $U screenshot "$O/symbols.hold-dash.png" >/dev/null 2>&1 ) & S=$!
axe batch --udid $U --step "touch -x 568 -y 948 --down" --step "sleep 2.5" --step "touch -x 568 -y 948 --up" >/dev/null; wait $S; sleep 0.8; r "hold « - », then lift"
} | tee "$O/symbols.txt"
kill -INT $V; wait $V 2>/dev/null
xcrun simctl io $U screenshot "$O/symbols.end.png" >/dev/null 2>&1
