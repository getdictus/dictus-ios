#!/bin/bash
# shot.sh udid screen outname [extra args...]
U=$1; S=$2; OUT=$3; shift 3
xcrun simctl terminate $U solutions.pivi.design783 >/dev/null 2>&1
sleep 0.5
xcrun simctl launch $U solutions.pivi.design783 -screen $S "$@" >/dev/null
sleep ${WAIT:-3.5}
argent run screenshot --udid $U --scale 1 --out /tmp/iris-design783/shots/$OUT.png >/dev/null 2>&1
sips -g pixelWidth -g pixelHeight /tmp/iris-design783/shots/$OUT.png | tail -2 | awk '{printf "%s ", $2}'; echo $OUT
