#!/bin/bash
cd /tmp/iris-design783/app; source ../sims.env
SCREENS="home recording history models settings pro paywall onboarding"
for pair in ipad11:$P11 ipad13:$P13 mini:$MINI; do n=${pair%%:*}; u=${pair#*:}
  for o in Portrait LandscapeLeft; do
    argent run rotate --udid $u --orientation $o >/dev/null 2>&1; sleep 2
    on=portrait; [ $o = LandscapeLeft ] && on=landscape
    for s in $SCREENS; do WAIT=5 ./shot.sh $u $s $n-$s-$on
      [ $on = landscape ] && sips -r 270 ../shots/$n-$s-$on.png >/dev/null
    done
  done
  argent run rotate --udid $u --orientation Portrait >/dev/null 2>&1
done
echo DONE
