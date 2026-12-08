#!/bin/bash
cd /tmp/iris-design783/app; source ../sims.env
for pair in ipad11:$P11 ipad13:$P13 mini:$MINI; do n=${pair%%:*}; u=${pair#*:}
  for o in Portrait LandscapeLeft; do
    argent run rotate --udid $u --orientation $o >/dev/null 2>&1; sleep 2
    on=portrait; [ $o = LandscapeLeft ] && on=landscape
    for s in onboarding recording; do WAIT=5 ./shot.sh $u $s $n-$s-$on; [ $on = landscape ] && sips -r 270 ../shots/$n-$s-$on.png >/dev/null; done
  done
  argent run rotate --udid $u --orientation Portrait >/dev/null 2>&1
done
# first-party references
argent run rotate --udid $P13 --orientation LandscapeLeft >/dev/null 2>&1; sleep 2
for app in reminders:com.apple.reminders settings:com.apple.Preferences; do n=${app%%:*}; b=${app#*:}
  xcrun simctl launch $P13 $b >/dev/null; sleep 5
  argent run screenshot --udid $P13 --scale 1 --out ../shots/sim-$n-ipad13-landscape.png >/dev/null 2>&1; sips -r 270 ../shots/sim-$n-ipad13-landscape.png >/dev/null
  xcrun simctl terminate $P13 $b; done
argent run rotate --udid $P13 --orientation Portrait >/dev/null 2>&1
fold(){ argent run fold --udid $DUO --posture $1 >/dev/null 2>&1; sleep 2; }
rot(){ argent run rotate --udid $DUO --orientation $1 >/dev/null 2>&1; sleep 2; }
rot Portrait; fold open
for s in onboarding recording; do WAIT=5 ./shot.sh $DUO $s duo-open-$s; sips -r 90 ../shots/duo-open-$s.png >/dev/null; done
WAIT=5 ./shot.sh $DUO recording duo-open-recording-today -balance safe; sips -r 90 ../shots/duo-open-recording-today.png >/dev/null
fold half-open
for s in onboarding recording; do WAIT=5 ./shot.sh $DUO $s duo-half-book-$s; sips -r 90 ../shots/duo-half-book-$s.png >/dev/null; done
rot LandscapeLeft; WAIT=5 ./shot.sh $DUO recording duo-half-tabletop-recording; rot Portrait
fold closed
for s in onboarding recording; do WAIT=5 ./shot.sh $DUO $s duo-closed-$s; done
fold open
echo DONE
