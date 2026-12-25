#!/bin/zsh
# serie4.sh <sim> <devtype|-> <tag> <steps...>: passes of 20 min at most until every step is done; lock given back, simulator off and 60 s between two.
K=~/Library/Caches/k1387; cd $K/m87 || exit 1; export TMPDIR=$K/tmp PYTHONPYCACHEPREFIX=$K/tmp; L=/tmp/swipe-xcode.lock
N=$1; DEV=$2; TAG=$3; shift 3; echo "work $PWD tmp $TMPDIR"
for pass in 1 2 3 4; do
  t=0
  while :; do
    load=$(sysctl -n vm.loadavg | awk '{print int($2)}'); free=$(df -k /System/Volumes/Data | tail -1 | awk '{print int($4*1.024/1000000)}')
    if [ ! -e $L ] && [ $load -le 30 ] && [ $free -ge 30 ] && ! pgrep -x "xcodebuild|cargo|tauri" >/dev/null; then mkdir $L 2>/dev/null && break; fi
    t=$((t+5)); [ $t -ge 1200 ] && { echo "WAITED 20 min: load $load free $free lock $(cat $L/* 2>/dev/null)"; exit 9; }
    sleep 5; done
  echo "1387 $(date +%T) pid $$" > $L/owner; echo "pass $pass lock $(date +%T) $(uptime) free $free"
  G=r2-$TAG-$(date +%H%M).log; python3 all.py $N $DEV $TAG "$@" > $G 2>&1; rc=$?; echo "exit $rc $(date +%T) $G $(uptime | sed 's/.*load/load/')"
  if [ -s $N.udid ]; then U=$(cat $N.udid); xcrun simctl shutdown $U; pkill -f "hid-broker --udid $U"; fi
  if grep -q "^1387 .*pid $$\$" $L/owner; then rm $L/owner; rmdir $L; echo "given back $(date +%T)"; else echo "LOCK NOT MINE, left alone"; exit 5; fi
  grep -q '^FIN' $G && ! grep -q REMAINS $G && { echo ALLDONE; exit 0; }
  [ $rc -eq 3 ] || [ $rc -eq 0 ] || { echo "STOPPED rc $rc"; exit $rc; }
  DEV=-; sleep 60
done
