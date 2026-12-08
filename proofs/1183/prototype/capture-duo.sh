#!/bin/bash
cd /tmp/iris-design783/app; source ../sims.env
SCREENS="home recording history models settings pro paywall onboarding"
fold(){ argent run fold --udid $DUO --posture $1 >/dev/null 2>&1; sleep 2; }
rot(){ argent run rotate --udid $DUO --orientation $1 >/dev/null 2>&1; sleep 2; }
rot Portrait
fold open
for s in $SCREENS; do WAIT=5 ./shot.sh $DUO $s duo-open-$s; sips -r 90 ../shots/duo-open-$s.png >/dev/null; done
for s in home recording; do WAIT=5 ./shot.sh $DUO $s duo-open-$s-today -balance safe; sips -r 90 ../shots/duo-open-$s-today.png >/dev/null; done
fold half-open
for s in $SCREENS; do WAIT=5 ./shot.sh $DUO $s duo-half-book-$s; sips -r 90 ../shots/duo-half-book-$s.png >/dev/null; done
rot LandscapeLeft
for s in home recording history; do WAIT=5 ./shot.sh $DUO $s duo-half-tabletop-$s; done
rot Portrait
fold closed
for s in $SCREENS; do WAIT=5 ./shot.sh $DUO $s duo-closed-$s; done
fold open
echo DONE
