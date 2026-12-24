#!/bin/bash
# bench.sh <label>: replays that share no setting run together; the others one at a time.
set -u
S=$(cd "$(dirname "$0")/.." && pwd); L=$1; U=$(cat $S/udid)
REL="--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday"
EN=en,en-typos,en-r1,en-r2,en-1110-typos,en-its,en-retro-typos,en-held-typos
R="tools/keyboard-bench/run.sh --udid $U --corpus $S/bench/corpus --runs $S/bench/runs --no-build"
O=$S/bench/out/$L; mkdir -p $O
go() { n=$1; shift; $R "$@" $REL --out $O/$n > $O/$n.md 2> $O/$n.err; }
go mono --langs $EN &
for t in 1 2 3 4; do go tato$t --langs en-tato$t & done
wait
go bil --langs $EN --bilingual --types-french
go learned --langs en-learned
go fr --langs fr,fr-1110-typos,fr-1265,fr-slang --bilingual
go pair --pair fr,en
grep -il "fatal" $O/*.err
exit 0
