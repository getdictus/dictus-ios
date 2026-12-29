#!/bin/bash
# gest.sh <iphone|ipad> <before|after>: boots the simulator, installs, plays the asked gestures, shuts down.
H=$(cd "$(dirname "$0")"; pwd); D=$H/../..; U=$(cat $D/$1.udid); O=$D/proofs/runs/final-$1-$2; mkdir -p $O $H/out
trap 'xcrun simctl shutdown $U' EXIT
xcrun simctl boot $U; xcrun simctl bootstatus $U >/dev/null
xcrun simctl install $U $D/apps/$2.app; xcrun simctl install $U $D/apps/ReturnHost.app
xcrun simctl launch $U local.returnhost -mode view >/dev/null; sleep 6
if [ $1 = iphone ]; then R="357 771"; L="268 717"; G="43 834"; else R="774 996"; L="639 996"; G="40 1128"; fi
export PATH=$HOME/.local/bin:$PATH
if [ ! -f $D/$1.kbd ]; then
  axe tap --label Continue --udid $U >/dev/null 2>&1; axe tap --label Continuer --udid $U >/dev/null 2>&1; sleep 1.5
  xcrun simctl io $U screenshot $O/start.png >/dev/null 2>&1
  $H/kbd.sh $U $G dictus 2>&1 | grep -q Error && { cp $H/out/kbd-now.png $D/view/fail.png; echo "NO DICTUS KEYBOARD"; exit 3; }
  touch $D/$1.kbd
fi
sleep 1.5; xcrun simctl io $U screenshot $O/keyboard.png >/dev/null 2>&1; uptime > $O/uptime.txt
g() { $H/gesture.sh $U $O "$@"; }
[ "$3" = accent ] || { g tap 3 $R 0.08; g hold 3 $R 0.7; g long 3 $R 2.5; g hold-slide-letter 3 $R 0.9 $L; }
if [ $1 = ipad ]; then $H/slide-back.sh $U $O tab-and-back 3 $R 40 931; g accent 3 230 931 1.8; else g accent-pick 3 102 611 1.2 112 556; fi
