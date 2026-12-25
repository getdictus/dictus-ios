#!/bin/bash
# Steps 3 to 5 on the committed script, one after the other. Stops when the load is above 30.
O=<work>; export TMPDIR=$O/t; H=$PWD/scripts/heavy.sh
calm() { l=$(sysctl -n vm.loadavg | awk '{print $2}'); echo "[$(date +%T)] $1 load $l pressure $(sysctl -n kern.memorystatus_vm_pressure_level) builds [$(pgrep -x xcodebuild cargo swift-build | tr '\n' ' ')]"
  if [ "$(echo "$l > 30" | bc)" = 1 ]; then echo "DONE stopped: load"; exit 1; fi; }
echo "head $(git rev-parse HEAD) heavy.sh blob $(git rev-parse HEAD:scripts/heavy.sh) = file $(git hash-object scripts/heavy.sh)"
for i in 1 2 3; do calm "checks pass $i"
  bash $O/heavy-test-v2.sh $H >$O/t4-heavy$i.txt 2>&1; bash $O/review-test-v3.sh $H >$O/t4-review$i.txt 2>&1
  grep -hE 'FAIL|failed$' $O/t4-heavy$i.txt $O/t4-review$i.txt; done
for i in 1 2 3; do calm "survivor 40 x, round $i"
  bash $O/race.sh $H $O/t/t4-race$i >$O/t4-race$i.txt 2>&1; sort $O/t4-race$i.txt | uniq -c; done
for i in 1 2 3; do calm "hand-over pass $i"
  bash $O/handover-v2.sh $H $O/t4-hand$i.tsv
  for k in heavy loop; do awk -v k=$k '$1==k{print $2}' $O/t4-hand$i.tsv | sort -n | awk -v k=$k '{a[NR]=$1} END{print k,NR,"median",(a[NR/2]+a[NR/2+1])/2,"max",a[NR]}'; done; done
calm end; echo "DONE all"
