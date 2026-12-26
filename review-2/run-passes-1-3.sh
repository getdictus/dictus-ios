#!/bin/bash
# Final series: 3 full passes, whatever their result; then survivor x120, red run, one hand-over pass.
O=WORK; export TMPDIR=$O/t; H=$PWD/scripts/heavy.sh
ld() { sysctl -n vm.loadavg | awk '{print $2}'; }
heavies() { pgrep -x 'xcodebuild|cargo|tauri|swift-build|swift-test' | wc -l | tr -d ' '; }
sum() { echo "$(grep -c '^ok' $1) ok, $(grep -c '^FAIL' $1) failed; $(grep '^FAIL' $1 | tr '\n' ';')"; }
echo "head $(git rev-parse HEAD) blob $(git hash-object $H) committed $(git rev-parse HEAD:scripts/heavy.sh)"
for i in 1 2 3; do a=$(ld); s=$(date +%T); b=$(heavies)
  bash $O/heavy-test-v3.sh $H >$O/t6-heavy$i.txt 2>&1
  bash $O/review-test-v3.sh $H >$O/t6-review$i.txt 2>&1
  bash $O/points-test-v2.sh $H >$O/t6-points$i.txt 2>&1
  echo "[$s-$(date +%T)] pass $i, load before $a after $(ld), builds running $b/$(heavies)"
  for k in heavy review points; do echo "   $k: $(sum $O/t6-$k$i.txt)"; done
done
for i in 1 2 3; do a=$(ld); bash $O/race.sh $H $O/t/race6-$i >$O/t6-race$i.txt 2>&1; echo "survivor $i: $(grep -c '^good' $O/t6-race$i.txt) good, $(grep -c BAD $O/t6-race$i.txt) bad, load $a -> $(ld)"; done
a=$(ld); bash $O/points-test-v2.sh $O/heavy-9e7ee597.sh >$O/t6-points-red.txt 2>&1; echo "red on 9e7ee597: $(sum $O/t6-points-red.txt) load $a -> $(ld)"
a=$(ld); bash $O/handover-v2.sh $H $O/t6-hand.tsv >/dev/null 2>&1; echo "hand-over load $a -> $(ld)"
for k in heavy loop; do grep "^$k" $O/t6-hand.tsv | cut -f2 | sort -n | awk -v k=$k '{v[NR]=$1} END{print "  " k, "n=" NR, "median", (v[int((NR+1)/2)]+v[int(NR/2)+1])/2, "max", v[NR]}'; done
echo SERIES-DONE
