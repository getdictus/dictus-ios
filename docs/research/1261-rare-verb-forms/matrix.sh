#!/usr/bin/env bash
# One trie configuration through every run of this study.
#
#   UDID=<simulator> OUT=<dir> docs/research/1261-rare-verb-forms/matrix.sh <worktree> <dict> <label> [--private]
#
# <worktree> holds a keyboard bench already built (tools/keyboard-bench/run.sh, which
# copies the dictionaries into build/keyboard-bench/bin/); <dict> replaces its French
# trie for the replay. Each run writes <OUT>/<label>/<run>.md. --private also replays
# the bilingual pair and Pierre's two device sessions, whose journals are not in the
# repository (~/dev/swipe-private). Restore the worktree's own trie afterwards.
set -euo pipefail
WT="$1"; DICT="$2"; LABEL="$3"; EXTRA="${4:-}"
: "${UDID:?set UDID}" "${OUT:?set OUT}"
STUDY="$(cd "$(dirname "$0")" && pwd)"
FLAGS="--spatial --apple-dictionary --capital-i --elision-letter --french-everyday --contractions"
DEST="$OUT/$LABEL"; mkdir -p "$DEST"
cp "$DICT" "$WT/build/keyboard-bench/bin/fr_spellcheck.dict"
cd "$WT"
run() { local name="$1"; shift
  tools/keyboard-bench/run.sh --udid "$UDID" --no-build $FLAGS "$@" --out "$DEST/$name" > "$DEST/$name.md" 2> "$DEST/$name.err"
  echo "$LABEL $name done"; }
run main --bilingual --langs fr,fr-learned,fr-slang,fr-1016
# corpus-rare: three passes of its sentences (make_runs.py --passes 3), written to RARE_RUNS.
run rare --bilingual --langs fr --corpus tools/keyboard-bench/corpus-rare --runs "${RARE_RUNS:?set RARE_RUNS}"
run study --bilingual --langs fr-1261,fr-1261-plain --corpus "$STUDY/corpus" --runs "${STUDY_RUNS:-$STUDY/runs}"
if [[ "$EXTRA" == "--private" ]]; then
  run pair --pair fr,en
  run s1 --bilingual --langs fr-device --corpus ~/dev/swipe-private/drun/corpus --runs ~/dev/swipe-private/drun/runs
  run s2 --bilingual --langs fr-journal --corpus ~/dev/swipe-private/jrun/corpus --runs ~/dev/swipe-private/jrun/runs
fi
