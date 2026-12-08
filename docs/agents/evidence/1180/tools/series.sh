#!/bin/zsh
# series.sh <device>: develop, then the branch with the switch off, then on, fresh upright and
# turned each, and the pixel comparison of each against develop below the probe's status text.
S=${0:A:h:h}; U=$(cat $S/udid); D=$1; OUT=$S/proofs/$D; mkdir -p $OUT
xcrun simctl install $U $S/apps/develop.app
G=$(xcrun simctl get_app_container $U com.pivi.dictus groups 2>/dev/null | awk '/group.solutions.pivi.dictus/{print $2}')
PL=$G/Library/Preferences/group.solutions.pivi.dictus
[ -n "$G" ] || { echo "no App Group container"; exit 3; }
echo "App Group plist: $PL"
$S/tools/capture.sh $OUT develop
xcrun simctl install $U $S/apps/branch.app
echo "key before off run: $(xcrun simctl spawn $U defaults read $PL dictus.keyboard.iPadLayout 2>&1 | tail -1)"
$S/tools/capture.sh $OUT branch-switch-off
xcrun simctl spawn $U defaults write $PL dictus.keyboard.iPadLayout -bool YES
ON=$(xcrun simctl spawn $U defaults read $PL dictus.keyboard.iPadLayout); echo "key for on run: $ON"; [ "$ON" = 1 ] || exit 4
echo "in the container file: $(plutil -extract dictus.keyboard.iPadLayout raw $PL.plist)"
$S/tools/capture.sh $OUT branch-switch-on
xcrun simctl spawn $U defaults delete $PL dictus.keyboard.iPadLayout
for pose in portrait landscape; do
  SC=$(sips -g pixelWidth $OUT/develop-$pose.png | awk '/pixelWidth/{print $2}')
  for v in branch-switch-off branch-switch-on; do
    echo "$D $pose $v vs develop, below ${FROM:-440} pt: $($S/bin/imgdiff $OUT/develop-$pose.png $OUT/$v-$pose.png $((${FROM:-440} * ${SCALE:-2})))"
  done
done
