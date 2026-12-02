#!/usr/bin/env bash
# Bench driver for #1144: develop vs branch, Release flags. Waits for anyone else's build.
set -euo pipefail
W=/Users/pierre/.t3/worktrees/dictus/t3-6f8d7a0d-236b201e75ca402f
UDID=$(cat $W/build/udid)
R2=$W/build/r2/docs/research/1101-english-autocorrect/round-2
R1=$W/build/r2/docs/research/1101-english-autocorrect
O=$W/build/bench-out
REL="--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday"
FR="fr,fr-1016,fr-1109,fr-1110-typos,fr-device,fr-elision-typos,fr-slang"
gate() { while pgrep -x xcodebuild >/dev/null || pgrep -x cargo >/dev/null || pgrep -f "[t]auri dev|[t]auri build" >/dev/null; do echo "waiting for another build" >&2; sleep 30; done; }
run() { # root name nobuild args...
  local root=$1 name=$2 nb=$3; shift 3; gate
  echo "== $name" >&2
  $root/tools/keyboard-bench/run.sh --udid $UDID --out $O/$name $nb "$@" > $O/$name.report.md 2> $O/$name.log
}
mkdir -p $O
D=$W/build/wt-develop
B=$W
run $D dev-C ""            --langs en-us --corpus $R2/corpus --runs $R2/runs $REL --bilingual
run $D dev-mono --no-build --langs en-us --corpus $R2/corpus --runs $R2/runs $REL
run $B br-default ""       --langs en-us --corpus $R2/corpus --runs $R2/runs $REL --bilingual
run $B br-typesfr --no-build --langs en-us --corpus $R2/corpus --runs $R2/runs $REL --bilingual --types-french
run $D r1-dev-C --no-build   --langs en-us --corpus $R1/corpus --runs $R1/runs $REL --bilingual
run $B r1-br-default --no-build --langs en-us --corpus $R1/corpus --runs $R1/runs $REL --bilingual
run $D fr-dev --no-build   --langs $FR $REL --bilingual
run $B fr-br --no-build    --langs $FR $REL --bilingual
for i in 1 2 3; do
  run $D t-dev-$i --no-build --langs en-us --corpus $R2/corpus --runs $R2/runs $REL --bilingual
  run $B t-br-$i --no-build  --langs en-us --corpus $R2/corpus --runs $R2/runs $REL --bilingual
done
echo DONE >&2
