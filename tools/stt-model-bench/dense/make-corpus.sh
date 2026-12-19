#!/bin/bash
# #1164: builds a one-clip corpus of dense French dictation, for the capped-window check.
# fr-dense.txt (393 words, written for this check) read by macOS `say` at 380 words a
# minute: 71 s of speech, dense enough that Cohere Nano's 35 s windows exhaust their
# decode budget. Usage: make-corpus.sh <output dir>
set -euo pipefail
OUT=$1
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT/clips"
say -v Thomas -r 380 -f "$HERE/fr-dense.txt" -o "$OUT/fr-dense.aiff"
afconvert -f WAVE -d LEI16@16000 -c 1 "$OUT/fr-dense.aiff" "$OUT/fr-dense-raw.wav"
# Rewritten with a bare 44-byte header, the format readWAV expects.
python3 -I - "$OUT" "$HERE/fr-dense.txt" <<'PY'
import json, sys, wave
out, text = sys.argv[1], open(sys.argv[2]).read().strip()
src = wave.open(f"{out}/fr-dense-raw.wav", "rb")
frames = src.readframes(src.getnframes())
dst = wave.open(f"{out}/clips/fr-dense.wav", "wb")
dst.setnchannels(1); dst.setsampwidth(2); dst.setframerate(16000); dst.writeframes(frames); dst.close()
json.dump({"clips": [{"file": "clips/fr-dense.wav", "language": "fr", "text": text, "category": "dense"}]},
          open(f"{out}/manifest.json", "w"), ensure_ascii=False)
PY
rm "$OUT/fr-dense.aiff" "$OUT/fr-dense-raw.wav"
