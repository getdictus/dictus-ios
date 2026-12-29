#!/bin/bash
# lat.sh <udid> <x> <y> <app> <label>: 4 slants and 4 drags along, with the latency probe's lines.
S=$(cd "$(dirname "$0")"; pwd); export PATH=$HOME/.local/bin:$PATH; U=$1; O=$S/out/lat; mkdir -p $O
xcrun simctl install $U $S/builds/$4.app; xcrun simctl terminate $U local.trackpadhost 2>/dev/null; xcrun simctl launch $U local.trackpadhost >/dev/null; sleep 4
xcrun simctl spawn $U log stream --level debug --predicate 'eventMessage CONTAINS "lat1404"' > $O/$5.log 2>&1 & T=$!
for i in $(seq 40); do l=$(sysctl -n vm.loadavg | awk '{print int($2)}'); [ $l -lt 18 ] && break; sleep 5; done
uptime > $O/$5.uptime
$S/run.sh $U $2 $3 69 warm -30 0 0.5 30 0.8 1 $O/$5 >/dev/null; sleep 0.5; m=$(grep -c "handler_us" $O/$5.log)
$S/run.sh $U $2 $3 69 slant -60 30 0.5 30 0.8 4 $O/$5 | cut -c1-90; $S/run.sh $U $2 $3 69 left -60 0 0.5 30 0.8 4 $O/$5 | cut -c1-90
sleep 0.5; kill $T; grep handler_us $O/$5.log | tail -n +$((m+1)) > $O/$5.txt; wc -l < $O/$5.txt
