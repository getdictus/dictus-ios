#!/bin/bash
# bench2.sh <label>: Tatoeba on QWERTY (sentences without an apostrophe), then English and Tatoeba on
# AZERTY in one process (--layout writes a shared setting, so nothing else runs beside it).
set -u
S=$(cd "$(dirname "$0")/.." && pwd); L=$1; U=$(cat $S/udid)
REL="--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday"
R="tools/keyboard-bench/run.sh --udid $U --corpus $S/bench/corpus --runs $S/bench/runs --no-build"
O=$S/bench/out/$L
go() { n=$1; shift; $R "$@" $REL --out $O/$n > $O/$n.md 2> $O/$n.err; }
for t in 1 2 3 4; do go tatoq$t --langs en-tatoq$t & done; wait
go monoaz --layout azerty --langs en,en-typos,en-r1,en-r2,en-1110-typos,en-its,en-retro-typos,en-held-typos
go tatoaz --layout azerty --langs en-tato1,en-tato2,en-tato3,en-tato4
grep -il fatal $O/*q?.err $O/*az.err; exit 0
