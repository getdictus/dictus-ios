#!/bin/bash
# Final series on the committed head: one full pass of the 78 checks, a freeze probe beside, then the survivor x120.
O=WORK; export TMPDIR=$O/t; H=$PWD/scripts/heavy.sh
ld() { sysctl -n vm.loadavg | awk '{print $2}'; }
heavies() { pgrep -x 'xcodebuild|cargo|tauri|swift-build|swift-test' | wc -l | tr -d ' '; }
sum() { echo "$(grep -c '^ok' $1) ok, $(grep -c '^FAIL' $1) failed; $(grep -A1 '^FAIL' $1 | tr '\n' ';')"; }
echo "head $(git rev-parse HEAD) blob $(git hash-object $H) committed $(git rev-parse HEAD:scripts/heavy.sh)"
for i in 1; do a=$(ld); s=$(date +%T); b=$(heavies)
  perl $O/probe.pl >$O/t10-probe$i.txt & pr=$!
  bash $O/heavy-test-v4.sh $H >$O/t10-heavy$i.txt 2>&1
  bash $O/review-test-v3.sh $H >$O/t10-review$i.txt 2>&1
  bash $O/points-test-v2.sh $H >$O/t10-points$i.txt 2>&1
  bash $O/guards-test-v3.sh $H >$O/t10-guards$i.txt 2>&1
  kill $pr; wait $pr
  echo "[$s-$(date +%T)] pass $i, load before $a after $(ld), builds running $b/$(heavies) | $(tail -1 $O/t10-probe$i.txt)"
  for k in heavy review points guards; do echo "   $k: $(sum $O/t10-$k$i.txt)"; done
done
for i in 1 2 3; do a=$(ld); bash $O/race.sh $H $O/t/race9-$i >$O/t10-race$i.txt 2>&1; echo "survivor $i: $(grep -c '^good' $O/t10-race$i.txt) good, $(grep -c BAD $O/t10-race$i.txt) bad, load $a -> $(ld)"; done
echo SERIES-DONE
