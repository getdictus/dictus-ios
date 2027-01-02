cd <scratch>; U=$(cat udid-ipad)
for p in "develop avant" "fix apres"; do set -- $p; a=$1
for h in Host HostPhone; do
 bash ipad.sh $a ipad-$2-$h ipad; xcrun simctl terminate $U dev.s614.host
 if [ $h = HostPhone ]; then :; fi
 for v in ipad-j ipad-menu; do bash ipad.sh - ipad-$2-$h $v; done
 a=-; xcrun simctl uninstall $U dev.s614.host; xcrun simctl install $U host/HostPhone.app
done; done; xcrun simctl shutdown $U
for h in Host HostPhone; do for t in avant apres; do echo "== $h $t"; python3 suites.py ipad-$t-$h-ipad; done; for v in ipad-j ipad-menu; do for t in avant apres; do magick runs/ipad-$t-$h-$v/vue.png -crop 1668x820+0+1600 +repage runs/k-$t.png; done; echo "$h $v AE=$(magick compare -metric AE runs/k-avant.png runs/k-apres.png null: 2>&1)"; done; done; echo ALLDONE
