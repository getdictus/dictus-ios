#!/usr/bin/env bash
# Replays the touch runs through the Dictus keyboard and prints the report (#954).
#
# Compiles the unmodified layout and engine sources with DictusCore for the iOS
# Simulator and runs the result there with `simctl spawn`, the way
# tools/split-pass-bench does. Nothing is installed and no window opens; the
# simulator only supplies UIKit, which the layout and engine sources import.
#
# Usage:
#   tools/keyboard-bench/run.sh --udid <booted simulator UDID> [--out <dir>]
#       [--langs fr,en] [--width 402] [--height 216]
#       [--corpus <dir>] [--runs <dir>] [--hit plain|model] [--model <spec>] [--no-build]
#       [--debug] [--journal] [--spatial] [--spatial-tune <k=v,...>] [--layout azerty|qwerty|qwertz]
#       [--pair fr,en [--probe <word,previous|word,...>]] [--bilingual [--types-french]] [--lexicon a,ma] [--apple-dictionary]
#       [--capital-i] [--contractions] [--elision-letter] [--french-everyday] [--retroactive]
#       [--adaptive learn|frozen|monitor] [--adaptive-load <profile>] [--adaptive-save <profile>]
#       [--lm <model.gguf>] [--lm-weights <w,w,...>] [--lm-budget-ms <ms>] [--lm-next-budget-ms <ms>]
#       [--key-pause-ms <ms>] [--fresh]
#
# On a clean checkout of a develop commit, the result is kept outside the repository and the
# next identical replay reads it instead of compiling and typing again: baseline_cache.py says
# what "identical" covers. The report's commit line says which it was. A branch is always
# replayed. A kept result has no times (n/a): --fresh replays develop anyway, and keeps that.
#
# --lexicon loads those words as contacts / text replacements (#873), the way an iPhone
# hands its lexicon to the keyboard. The default is none, as on a fresh simulator.
# --width and --height are the key grid in points. The defaults are an iPhone 17
# held upright: 402 pt wide, and the 216 pt KeyboardHeightProvider gives a 6.3" screen.
# Writes taps.tsv, commits.tsv and texts.tsv to <dir>; prints the report on stdout.
#
# #949: --corpus and --runs replay other runs than the committed ones, --hit model picks
# each letter with DictusCore's KeyTargetModel (glue: tools/keyboard-bench/KeyTargetModel.swift)
# instead of today's hit test, --model sets its parameters (`sx=0.25,sy=0.25,core=0.25,w=1,floor=0.1`),
# and --no-build reuses the binary the previous run compiled. The spike's n-gram options
# (`ngram=1,nw=1`) are gone since step 2; replay them at df3b1dcf.
#
# #1001: --debug compiles DictusCore, the engine and the bench with DEBUG, as a Debug
# build of the keyboard is, so the typing journal exists; its toggle stays off.
# --journal turns the toggle on and writes the journal of the replay to <dir>/journal.log.
# The two give the journal's cost (taps.tsv's journal_ns) and show that it changes
# nothing the keyboard types (commits.tsv and texts.tsv identical).
#
# #1011: --spatial turns on the spatial decoder, as its Debug switch does in the keyboard:
# the space bar reads each word's taps before the trie reads its letters. --spatial-tune
# changes Hex's parameters for a sweep (`validMargin=inf`); see main.swift. --layout replays
# every language on that layout, for a device journal typed on another layout than the
# language's default; the bench puts the App Group's layouts back when it ends. With
# --pair, --spatial makes `mono-*` and `check` read the taps (#1015: the pair replay runs
# the spatial decoder, so #1010's refusal of --pair with --spatial is lifted); `detect`,
# #1010's policy, still reads the letters only and ignores the taps. Each pair run still
# names its layout in --langs.
# #1009: --pair replays a bilingual keyboard (primary,secondary): every run under the
# primary alone, the secondary alone, and language detection. --langs then takes corpus
# names with an optional layout (`en:qwerty`; default the primary's), and defaults to
# fr, en:qwerty, en, mixed, mixed-heldout and mixed-heldout-2. Writes pair.tsv and pair-cost.tsv and
# prints score_pair.py's report. --probe prints what both dictionaries answer for single
# words instead of replaying.
#
# #1015: --pair also replays the bilingual check (policy `check`), and with --spatial
# `mono-*` and `check` read the taps (`detect` reads the letters only). --bilingual types the monolingual runs on the bilingual
# check, the run's language primary and its partner as the keyboard decides it on a fresh install
# (#1144): English for a French run; for an English run, none unless --types-french, which adds a
# layout chosen for French (the user's sign that they type French), and then French.
#
# #1014: --adaptive turns on Adaptive touch (with --spatial, as in the keyboard): `learn`
# learns as the run types, `frozen` reads a profile and learns nothing, `monitor` reads it and
# only watches how it fits. --adaptive-load starts from a profile another run saved with
# --adaptive-save (learn on one device session, score on the other). Writes <dir>/adaptive.tsv:
# what the profile holds per key, as offsets in keycaps (no text), and <dir>/adaptive-status.txt:
# the keyboard's `adaptiveTouchStatus` summary and per-context report (#1081). --adaptive-tune
# changes Hex's activation gate for a sweep (`activeTaps=100,activeSessions=1`).
#
# A file exported from a Debug build's Developer section decodes on the Mac, no simulator:
# `swift run --package-path DictusCore -c release adaptive-touch-status <file.bin>`.
#
# #1102: --apple-dictionary turns on Apple's dictionary in English (an English word the list
# lacks is kept when UITextChecker knows it, `venmo` -> `Venmo`), as its Experiments switch
# does, in every replay (monolingual, --bilingual and --pair).
#
# #1103: --capital-i turns on the English pronoun's capital (`i` -> `I`, `im` -> `I'm`), as
# its Experiments switch does, in every replay (monolingual, --bilingual and --pair).
#
# #1079: --elision-letter turns on « Lettre avant l'apostrophe » (`k'experiéce` ->
# `l'expérience`, `c'c'est` -> `c'est`, a glued contraction against the typos), in every replay.
#
# #1104: --contractions turns on English contractions from the word pairs (`its` -> `it's`,
# `well see` -> `we'll see`, `wont` -> `won't`), as its Experiments switch does, in every
# replay (monolingual, --bilingual and --pair).
# #1078: --french-everyday turns on everyday French words (slang the list lacks is kept, and
# an unknown word of 5+ letters is not replaced by a correction costing 1.2 or more), as its
# Experiments switch does, in every replay (monolingual, --bilingual and --pair).
# #980: --retroactive lets the next word correct the word before it (`une machine a laver` ->
# `à laver`), as its Experiments switch does, in the monolingual and --bilingual replays. Off,
# the replay is develop's.
# #1148: --field <standard|url|email|webSearch> types the monolingual runs in that field: the
# letter page then gets the « . » key right of the space bar where the keyboard's rule
# (`FieldPeriodKey.isShown`) puts it, carved out of the bar. No switch. Default: a standard
# field, whose row has no key.
# #996: --lm turns the keyboard's language model on with a GGUF file, which needs
# llama.cpp (tools/keyboard-lm/build-llama.sh). With one weight in --lm-weights (default:
# the engine's) the replay writes to <dir>; with several, once per weight into
# <dir>/w<weight>/, one report each. --lm-budget-ms is how long a correction waits for the
# model, --lm-next-budget-ms how long the bar's next words do (the keyboard's 50 ms when
# only --lm-budget-ms is given; the space's engine_us leaves that wait out, as the keyboard
# does not make the space wait for them); unset, it waits for every answer, and taps.tsv's
# lm_ms column holds the model's time. --key-pause-ms waits that long before each key, as a
# typist's gap, outside every time measured (default 0: the keys back to back). The
# monolingual replay only: --pair and --bilingual never ask the model.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
UDID=""
OUT="$ROOT/build/keyboard-bench/out"
LANGS=""
WIDTH=402
HEIGHT=216
CORPUS="$ROOT/tools/keyboard-bench/corpus"
RUNS="$ROOT/tools/keyboard-bench/runs"
HIT="plain"
MODEL=""
BUILD_BENCH=1
DEBUG=0
JOURNAL=0
SPATIAL=0
SPATIAL_TUNE=""
LAYOUT=""
PAIR=""
PROBE=""
BILINGUAL=0
TYPES_FRENCH=0
ADAPTIVE=""
ADAPTIVE_LOAD=""
ADAPTIVE_SAVE=""
ADAPTIVE_TUNE=""
LEXICON=""
APPLE_DICTIONARY=0
ELISION_LETTER=0
FRENCH_EVERYDAY=0
CAPITAL_I=0
CONTRACTIONS=0
RETROACTIVE=0
FIELD="standard"
LM=""
LM_WEIGHTS=""
LM_BUDGET_MS=""
LM_NEXT_BUDGET_MS=""
KEY_PAUSE_MS=""
FRESH=0
ARGUMENTS=("$@")
while [[ $# -gt 0 ]]; do
    case "$1" in
        --udid) UDID="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --langs) LANGS="$2"; shift 2 ;;
        --width) WIDTH="$2"; shift 2 ;;
        --height) HEIGHT="$2"; shift 2 ;;
        --corpus) CORPUS="$(cd "$2" && pwd)"; shift 2 ;;
        --runs) RUNS="$(cd "$2" && pwd)"; shift 2 ;;
        --hit) HIT="$2"; shift 2 ;;
        --model) MODEL="$2"; shift 2 ;;
        --no-build) BUILD_BENCH=0; shift ;;
        --debug) DEBUG=1; shift ;;
        --journal) DEBUG=1; JOURNAL=1; shift ;;
        --spatial) SPATIAL=1; shift ;;
        --layout) LAYOUT="$2"; shift 2 ;;
        --spatial-tune) SPATIAL_TUNE="$2"; shift 2 ;;
        --pair) PAIR="$2"; shift 2 ;;
        --probe) PROBE="$2"; shift 2 ;;
        --bilingual) BILINGUAL=1; shift ;;
        --types-french) TYPES_FRENCH=1; shift ;;
        --adaptive) ADAPTIVE="$2"; shift 2 ;;
        --adaptive-tune) ADAPTIVE_TUNE="$2"; shift 2 ;;
        --adaptive-load) ADAPTIVE_LOAD="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
        --adaptive-save) ADAPTIVE_SAVE="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
        --lexicon) LEXICON="$2"; shift 2 ;;
        --apple-dictionary) APPLE_DICTIONARY=1; shift ;;
        --capital-i) CAPITAL_I=1; shift ;;
        --elision-letter) ELISION_LETTER=1; shift ;;
        --french-everyday) FRENCH_EVERYDAY=1; shift ;;
        --contractions) CONTRACTIONS=1; shift ;;
        --retroactive) RETROACTIVE=1; shift ;;
        --field) FIELD="$2"; shift 2 ;;
        --lm) LM="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
        --lm-weights) LM_WEIGHTS="$2"; shift 2 ;;
        --lm-budget-ms) LM_BUDGET_MS="$2"; shift 2 ;;
        --lm-next-budget-ms) LM_NEXT_BUDGET_MS="$2"; shift 2 ;;
        --key-pause-ms) KEY_PAUSE_MS="$2"; shift 2 ;;
        --fresh) FRESH=1; shift ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
[[ -n "$UDID" ]] || { echo "--udid is required" >&2; exit 2; }
[[ $FRESH == 0 || $BUILD_BENCH == 1 ]] || { echo "--fresh compiles: drop --no-build" >&2; exit 2; }
if [[ -z "$LANGS" ]]; then
    if [[ -n "$PAIR" ]]; then LANGS="fr,en:qwerty,en,mixed,mixed-heldout,mixed-heldout-2"; else LANGS="fr,en"; fi
fi
xcrun simctl list devices booted | grep -q "$UDID" || { echo "simulator $UDID is not booted" >&2; exit 1; }

BENCH="$ROOT/tools/keyboard-bench"
source "$BENCH/remove_own.sh"
# A DEBUG bench has its own build directory, so the two never reuse each other's binary.
BUILD="$ROOT/build/keyboard-bench$([[ $DEBUG == 1 ]] && echo -debug || true)$([[ -n $LM ]] && echo -lm || true)"
DEFINES=()
[[ $DEBUG == 1 ]] && DEFINES=(-D DEBUG)
# With --lm, DictusCore is compiled against llama.cpp's simulator slice, as Xcode compiles
# it once build-llama.sh has run, and the bench links the library.
LLAMA_FLAGS=()
LLAMA_LINK=()
if [[ -n $LM ]]; then
    [[ -z "$PAIR" && $BILINGUAL == 0 ]] || { echo "--lm replays the monolingual keyboard only" >&2; exit 2; }
    SLICE="$ROOT/DictusCore/LocalLlama/llama.xcframework/ios-arm64_x86_64-simulator"
    [[ -f $SLICE/libllama.a ]] || { echo "no llama.cpp: run tools/keyboard-lm/build-llama.sh" >&2; exit 1; }
    [[ -f $LM ]] || { echo "no model file $LM" >&2; exit 1; }
    LLAMA_FLAGS=(-I "$SLICE/Headers/llama")
    LLAMA_LINK=(-I "$SLICE/Headers/llama" "$SLICE/libllama.a" -framework Accelerate)
fi
BIN="$BUILD/bin"
SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
TARGET="arm64-apple-ios17.0-simulator"
# Without these the driver compiles the files one after the other: 256 s for DictusCore on an
# 8-core M1, 33 s with them. Each file is still optimised on its own, as before.
JOBS=(-enable-batch-mode -j "$(sysctl -n hw.ncpu)")
AOSP="$ROOT/DictusKeyboard/Vendored/AOSPTrie"
mkdir -p "$BUILD/obj" "$BIN" "$OUT"
# The spawned process does not run in this directory: hand it an absolute path.
OUT="$(cd "$OUT" && pwd)"

# A develop checkout's kept result (baseline_cache.py). `off` is any other checkout or an
# option that is never kept: the replay below is then exactly what it was without a cache.
baseline() {
    python3 -I "$BENCH/baseline_cache.py" "$1" --root "$ROOT" --udid "$UDID" --out "$OUT" \
        --corpus "$CORPUS" --runs "$RUNS" --langs "$LANGS" -- "${ARGUMENTS[@]}"
}
BEGUN="$(baseline begin)" || exit 1
read -r BASELINE NOTE <<< "$BEGUN"
echo "== baseline: $BASELINE $NOTE" >&2
[[ $BASELINE == off ]] && NOTE=""
SOURCE="$(git -C "$ROOT" rev-parse HEAD)"
if [[ $BASELINE == kept ]]; then
    echo "   nothing compiled, nothing typed, no time or memory measured: --fresh does" >&2
    # A binary of another commit must not serve the next --no-build.
    [[ "$(cat "$BIN/commit" 2>/dev/null)" == "$SOURCE" ]] || remove_own "${BIN:?}" keyboard-bench
elif [[ $BUILD_BENCH == 1 ]]; then
    remove_own "${BIN:?}" commit
    # Release settings of the DictusKeyboard target: Swift 5 mode, -O, no DEBUG, C++ gnu++20.
    echo "== DictusCore" >&2
    xcrun swiftc -target "$TARGET" -sdk "$SDK" -swift-version 5 -O "${JOBS[@]}" ${DEFINES[@]+"${DEFINES[@]}"} \
        ${LLAMA_FLAGS[@]+"${LLAMA_FLAGS[@]}"} -parse-as-library \
        -module-name DictusCore -emit-module -emit-module-path "$BUILD/DictusCore.swiftmodule" \
        -emit-library -static -o "$BUILD/libDictusCore.a" \
        $(find "$ROOT/DictusCore/Sources/DictusCore" -name '*.swift' | sort) 2>"$BUILD/dictuscore.log" \
        || { cat "$BUILD/dictuscore.log" >&2; exit 1; }

    echo "== AOSP trie" >&2
    for src in "$AOSP"/src/*.cpp "$AOSP/bridge/AOSPTrieBridge.mm"; do
        xcrun clang++ -target "$TARGET" -isysroot "$SDK" -std=gnu++20 -fobjc-arc -Os -w \
            -I "$AOSP/include" -I "$AOSP/bridge" -c "$src" -o "$BUILD/obj/$(basename "$src").o"
    done

    echo "== bench" >&2
    xcrun swiftc -target "$TARGET" -sdk "$SDK" -swift-version 5 -O "${JOBS[@]}" ${DEFINES[@]+"${DEFINES[@]}"} \
        -I "$BUILD" -L "$BUILD" -lDictusCore -lc++ ${LLAMA_LINK[@]+"${LLAMA_LINK[@]}"} \
        -import-objc-header "$AOSP/bridge/AOSPTrieBridge.h" \
        "$ROOT/DictusKeyboard/TextPrediction/TextPredictionEngine.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/AOSPTrieEngine.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/SpatialAutocorrect.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/AppleDictionaryAutocorrect.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/ElisionLetterAutocorrect.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/ContractionChoice.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/RetroactiveChoice.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/BilingualAutocorrect.swift" \
        "$ROOT/DictusKeyboard/TextPrediction/TrieLanguageEvidence.swift" \
        "$ROOT/DictusKeyboard/KeyboardLayouts.swift" \
        "$ROOT/DictusKeyboard/Vendored/Models/KeyDefinition.swift" \
        "$ROOT/DictusKeyboard/Vendored/Models/KeyboardDefinition.swift" \
        "$ROOT/DictusKeyboard/Vendored/Models/SystemKeys.swift" \
        "$BENCH/DeviceContext.swift" \
        "$BENCH/KeyTargetModel.swift" \
        "$BENCH/Journal.swift" \
        "$BENCH/Bilingual.swift" \
        "$BENCH/main.swift" \
        "$BUILD"/obj/*.o -o "$BIN/keyboard-bench"

    # The engine finds its dictionaries through Bundle.main, which for a bare
    # executable is the directory it sits in.
    cp "$ROOT"/DictusKeyboard/Resources/*_spellcheck.dict \
       "$ROOT"/DictusKeyboard/Resources/*_ngrams.dict \
       "$ROOT"/DictusKeyboard/Resources/*_frequency.json \
       "$ROOT"/DictusKeyboard/Resources/*.hextm "$BIN/"
    [[ $BASELINE == replay ]] && echo "$SOURCE" > "$BIN/commit"
fi
[[ $BASELINE == kept || -x "$BIN/keyboard-bench" ]] || {
    echo "no bench binary: run without --no-build first (on develop with --fresh, a kept result compiles nothing)" >&2
    exit 1
}

# Fixed hash seed. Some corrections are ties the engine breaks in Swift's hash order,
# which changes from one process to the next: "boue" and "meef" each came out two
# different ways over six runs (tools/keyboard-bench/README.md). With the seed fixed, a replay is repeatable and a change in
# the report is a change in the code. Drop the variable to see which words flip.
[[ $BASELINE == kept ]] || echo "== replay on $UDID" >&2
# The engine prints its load messages on stdout; they belong with the build log, not the report.
if [[ -n "$PAIR" ]]; then
    export SIMCTL_CHILD_SWIFT_DETERMINISTIC_HASHING=1 SIMCTL_CHILD_KB_CORPUS="$CORPUS" SIMCTL_CHILD_KB_RUNS="$RUNS" \
        SIMCTL_CHILD_KB_PAIR="$PAIR" SIMCTL_CHILD_KB_SPATIAL="$SPATIAL" SIMCTL_CHILD_KB_LAYOUT="$LAYOUT" \
        SIMCTL_CHILD_KB_SPATIAL_TUNE="$SPATIAL_TUNE" SIMCTL_CHILD_KB_TRACE="${KB_TRACE:-0}" \
        SIMCTL_CHILD_KB_APPLE_DICTIONARY="$APPLE_DICTIONARY" SIMCTL_CHILD_KB_CAPITAL_I="$CAPITAL_I" \
        SIMCTL_CHILD_KB_CONTRACTIONS="$CONTRACTIONS" SIMCTL_CHILD_KB_ELISION_LETTER="$ELISION_LETTER" \
        SIMCTL_CHILD_KB_FRENCH_EVERYDAY="$FRENCH_EVERYDAY"
    if [[ -n "$PROBE" ]]; then
        # The probe's table is the output: only the engine's messages start with "[".
        SIMCTL_CHILD_KB_PROBE="$PROBE" xcrun simctl spawn "$UDID" "$BIN/keyboard-bench" "$BENCH" "$LANGS" "$OUT" \
            "$WIDTH" "$HEIGHT" 2> >(grep -v "Lexicon creation for" >&2) | grep -v '^\['
        exit 0
    fi
    if [[ $BASELINE != kept ]]; then
        xcrun simctl spawn "$UDID" "$BIN/keyboard-bench" "$BENCH" "$LANGS" "$OUT" "$WIDTH" "$HEIGHT" \
            2> >(grep -v "Lexicon creation for" >&2) >&2
    fi
    if [[ $BASELINE == replay ]]; then NOTE="$(baseline finish)" || exit 1; fi
    python3 -I "$BENCH/score_pair.py" --note "$NOTE" --commit "$(git -C "$ROOT" rev-parse HEAD)" --pair "$PAIR" --dir "$OUT"
    exit 0
fi
# #996: one replay per language-model weight; without --lm, one replay, model off.
WEIGHTS="${LM_WEIGHTS:-}"
[[ -n $LM ]] || WEIGHTS=""
IFS=',' read -r -a WEIGHT_LIST <<< "${WEIGHTS:-default}"
for WEIGHT in "${WEIGHT_LIST[@]}"; do
[[ $WEIGHT == default ]] && WEIGHT=""
RUN_OUT="$OUT"
if [[ ${#WEIGHT_LIST[@]} -gt 1 ]]; then RUN_OUT="$OUT/w$WEIGHT"; mkdir -p "$RUN_OUT"; fi
[[ $BASELINE == kept ]] || \
SIMCTL_CHILD_SWIFT_DETERMINISTIC_HASHING=1 SIMCTL_CHILD_KB_JOURNAL="$JOURNAL" \
SIMCTL_CHILD_KB_ADAPTIVE="$ADAPTIVE" SIMCTL_CHILD_KB_ADAPTIVE_TUNE="$ADAPTIVE_TUNE" SIMCTL_CHILD_KB_ADAPTIVE_LOAD="$ADAPTIVE_LOAD" SIMCTL_CHILD_KB_ADAPTIVE_SAVE="$ADAPTIVE_SAVE" \
SIMCTL_CHILD_KB_SPATIAL="$SPATIAL" SIMCTL_CHILD_KB_LAYOUT="$LAYOUT" SIMCTL_CHILD_KB_SPATIAL_TUNE="$SPATIAL_TUNE" \
SIMCTL_CHILD_KB_BILINGUAL="$BILINGUAL" SIMCTL_CHILD_KB_TYPES_FRENCH="$TYPES_FRENCH" SIMCTL_CHILD_KB_TRACE="${KB_TRACE:-0}" \
SIMCTL_CHILD_KB_LM="$LM" SIMCTL_CHILD_KB_LM_WEIGHT="$WEIGHT" SIMCTL_CHILD_KB_LM_BUDGET_MS="$LM_BUDGET_MS" SIMCTL_CHILD_KB_LM_NEXT_BUDGET_MS="$LM_NEXT_BUDGET_MS" SIMCTL_CHILD_KB_KEY_PAUSE_MS="$KEY_PAUSE_MS" \
SIMCTL_CHILD_KB_CORPUS="$CORPUS" SIMCTL_CHILD_KB_RUNS="$RUNS" SIMCTL_CHILD_KB_HIT="$HIT" SIMCTL_CHILD_KB_MODEL="$MODEL" \
SIMCTL_CHILD_BENCH_LEXICON="$LEXICON" SIMCTL_CHILD_KB_APPLE_DICTIONARY="$APPLE_DICTIONARY" \
SIMCTL_CHILD_KB_CAPITAL_I="$CAPITAL_I" SIMCTL_CHILD_KB_CONTRACTIONS="$CONTRACTIONS" \
SIMCTL_CHILD_KB_ELISION_LETTER="$ELISION_LETTER" SIMCTL_CHILD_KB_FRENCH_EVERYDAY="$FRENCH_EVERYDAY" \
SIMCTL_CHILD_KB_RETROACTIVE="$RETROACTIVE" SIMCTL_CHILD_KB_FIELD="$FIELD" \
    xcrun simctl spawn "$UDID" "$BIN/keyboard-bench" "$BENCH" "$LANGS" "$RUN_OUT" "$WIDTH" "$HEIGHT" \
    2> >(grep -v "Lexicon creation for" >&2) >&2

if [[ $BASELINE == replay ]]; then NOTE="$(baseline finish)" || exit 1; fi
python3 -I "$BENCH/score.py" --note "$NOTE" --commit "$(git -C "$ROOT" rev-parse HEAD)" \
    --keyboard "Dictus (replay, ${WIDTH}x${HEIGHT} pt grid, hit test: $HIT${MODEL:+ $MODEL}$([[ $SPATIAL == 1 ]] && echo ", spatial decoder${SPATIAL_TUNE:+ $SPATIAL_TUNE}" || true)${ADAPTIVE:+, adaptive touch $ADAPTIVE${ADAPTIVE_TUNE:+ $ADAPTIVE_TUNE}}$([[ $BILINGUAL == 1 ]] && echo ", bilingual check" || true)$([[ $APPLE_DICTIONARY == 1 ]] && echo ", Apple's dictionary in English" || true)$([[ $CAPITAL_I == 1 ]] && echo ", English capital I" || true)$([[ $CONTRACTIONS == 1 ]] && echo ", English contractions" || true)$([[ $ELISION_LETTER == 1 ]] && echo ", letter before the apostrophe" || true)$([[ $FRENCH_EVERYDAY == 1 ]] && echo ", everyday French words" || true)$([[ $RETROACTIVE == 1 ]] && echo ", retroactive correction" || true)${LM:+, language model $(basename "$LM") w=${WEIGHT:-default}}, field $FIELD$([[ $DEBUG == 1 ]] && echo ", DEBUG, journal $([[ $JOURNAL == 1 ]] && echo on || echo off)" || true))" --dir "$RUN_OUT"
done
