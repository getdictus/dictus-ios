#!/bin/zsh
# capture.sh <outdir> <prefix>: the first keyboard in KbProbe, fresh upright then fresh turned.
# The host and the keyboard extension are restarted before each pose, the device turned with
# `rotate` (Simulator's Rotate-menu GSEvent, from the #1167 study's tools).
S=${0:A:h:h}; U=$(cat $S/udid); OUT=$1; P=$2; mkdir -p $OUT
fresh() {
  xcrun simctl terminate $U study.kbprobe 2>/dev/null
  xcrun simctl terminate $U com.pivi.dictus.keyboard 2>/dev/null
  sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep ${WAIT:-8}
}
$S/bin/rotate $U 1; sleep 2; fresh; xcrun simctl io $U screenshot $OUT/$P-portrait.png >/dev/null 2>&1
$S/bin/rotate $U 4; sleep 2; fresh; xcrun simctl io $U screenshot $OUT/$P-landscape.png >/dev/null 2>&1
xcrun simctl terminate $U study.kbprobe 2>/dev/null
$S/bin/rotate $U 1; sleep 1
echo "$P: $(sips -g pixelWidth -g pixelHeight $OUT/$P-portrait.png | tail -2 | awk '{print $2}' | tr '\n' 'x') $(sips -g pixelWidth -g pixelHeight $OUT/$P-landscape.png | tail -2 | awk '{print $2}' | tr '\n' 'x')"
