#!/bin/bash
# One full pass of the 60 checks on the merged head, same checks and limits.
O=WORK; export TMPDIR=$O/t; H=$PWD/scripts/heavy.sh
ld() { sysctl -n vm.loadavg | awk '{print $2}'; }
heavies() { pgrep -x 'xcodebuild|cargo|tauri|swift-build|swift-test' | wc -l | tr -d ' '; }
sum() { echo "$(grep -c '^ok' $1) ok, $(grep -c '^FAIL' $1) failed; $(grep -A1 '^FAIL' $1 | tr '\n' ';')"; }
echo "head $(git rev-parse HEAD) blob $(git hash-object $H)"; a=$(ld); b=$(heavies); s=$(date +%T)
bash $O/heavy-test-v4.sh $H >$O/t8-heavy.txt 2>&1
bash $O/review-test-v3.sh $H >$O/t8-review.txt 2>&1
bash $O/points-test-v2.sh $H >$O/t8-points.txt 2>&1
echo "[$s-$(date +%T)] load before $a after $(ld), builds running $b/$(heavies)"
for k in heavy review points; do echo "   $k: $(sum $O/t8-$k.txt)"; done; echo SERIES-DONE
