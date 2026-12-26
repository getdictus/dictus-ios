#!/bin/bash
# Three more full passes, same checks and limits, with the values shown and a freeze probe beside.
O=WORK; export TMPDIR=$O/t; H=$PWD/scripts/heavy.sh
ld() { sysctl -n vm.loadavg | awk '{print $2}'; }
sum() { echo "$(grep -c '^ok' $1) ok, $(grep -c '^FAIL' $1) failed; $(grep -A1 '^FAIL' $1 | tr '\n' ';')"; }
echo "blob $(git hash-object $H)"
for i in 4 5 6; do a=$(ld); s=$(date +%T)
  perl $O/probe.pl >$O/t7-probe$i.txt & pr=$!
  bash $O/heavy-test-v4.sh $H >$O/t7-heavy$i.txt 2>&1
  bash $O/review-test-v3.sh $H >$O/t7-review$i.txt 2>&1
  bash $O/points-test-v2.sh $H >$O/t7-points$i.txt 2>&1
  kill $pr; wait $pr
  echo "[$s-$(date +%T)] pass $i, load before $a after $(ld) | $(tail -1 $O/t7-probe$i.txt)"
  for k in heavy review points; do echo "   $k: $(sum $O/t7-$k$i.txt)"; done
done; echo SERIES-DONE
