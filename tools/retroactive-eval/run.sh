#!/usr/bin/env bash
# Measures the French retroactive corrections (#980) on Tatoeba's French sentences, on the Mac.
#
# Usage: tools/retroactive-eval/run.sh [--show N]
#
# Reads the sentences tools/a-grave-eval downloads (build/a-grave-eval/fra_sentences.tsv,
# CC BY 2.0 FR, tatoeba.org), downloading them the same way if they are missing, compiles
# DictusCore from the working tree and prints the table.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CORPUS_DIR="$ROOT/build/a-grave-eval"
CORPUS="$CORPUS_DIR/fra_sentences.tsv"
BUILD="$ROOT/build/retroactive-eval"
mkdir -p "$CORPUS_DIR" "$BUILD"

if [[ ! -s "$CORPUS" ]]; then
    curl -sfL -o "$CORPUS.bz2" "https://downloads.tatoeba.org/exports/per_language/fra/fra_sentences.tsv.bz2"
    bunzip2 -f "$CORPUS.bz2"
fi

# Without these the driver compiles the files one after the other: 256 s for DictusCore on an
# 8-core M1, 33 s with them. Each file is still optimised on its own, as before.
JOBS=(-enable-batch-mode -j "$(sysctl -n hw.ncpu)")
SOURCES=()
while IFS= read -r source; do SOURCES+=("$source"); done \
    < <(find "$ROOT/DictusCore/Sources/DictusCore" -name '*.swift' | sort)
xcrun swiftc -swift-version 5 -O "${JOBS[@]}" -parse-as-library \
    -module-name DictusCore -emit-module -emit-module-path "$BUILD/DictusCore.swiftmodule" \
    -emit-library -static -o "$BUILD/libDictusCore.a" "${SOURCES[@]}"
xcrun swiftc -swift-version 5 -O -I "$BUILD" -L "$BUILD" -lDictusCore \
    "$ROOT/tools/retroactive-eval/main.swift" -o "$BUILD/retroactive-eval"

echo "corpus: $(wc -l < "$CORPUS" | tr -d ' ') Tatoeba sentences, $(date -r "$CORPUS" +%Y-%m-%d)"
"$BUILD/retroactive-eval" "$CORPUS" "$@"
