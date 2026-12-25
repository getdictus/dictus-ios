L=/tmp/swipe-xcode.lock
# clear <what>: takes the lock when the machine is free; exit 9 after 20 min.
take() { local t=0 load free
  while :; do
    load=$(sysctl -n vm.loadavg | awk '{print int($2)}'); free=$(df -k /System/Volumes/Data | tail -1 | awk '{print int($4*1.024/1000000)}')
    if [ ! -e $L ] && [ $load -le 30 ] && [ $free -ge 30 ] && ! pgrep -x "xcodebuild|cargo|tauri" >/dev/null; then mkdir $L 2>/dev/null && break; fi
    t=$((t+5)); [ $t -ge 1200 ] && { echo "WAITED 20 min: load $load free $free lock $(cat $L/owner 2>/dev/null)"; exit 9; }
    sleep 5; done
  echo "1387 $(date +%T) pid $$" > $L/owner; echo "lock $(date +%T) load $load free $free"; }
give() { if grep -q "^1387 .*pid $$\$" $L/owner 2>/dev/null; then rm $L/owner; rmdir $L; echo "given back $(date +%T)"; fi; }
trap give EXIT
trap 'exit 143' TERM INT HUP
