#!/bin/bash
# #1268: builds a corpus of short French and English dictations with scripted fillers
# ("euh", "hum", "um", "uh"), stutters ("que que"), false starts ("tu peux, euh, tu peux")
# and two traps a clean transcript must not touch: negations and a spoken self-correction
# ("deux, non, trois"). fillers.tsv holds what is said and what a clean transcript keeps.
# Read by macOS `say` (Thomas, Samantha). TTS fillers are not human hesitations: this set
# checks what clean mode removes, never how often people hesitate.
# Usage: make-corpus.sh <output dir>
set -euo pipefail
OUT=$1
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$OUT/clips"
tail -n +2 "$HERE/fillers.tsv" | while IFS=$'\t' read -r id language voice spoken clean; do
  say -v "$voice" -o "$OUT/$id.aiff" "$spoken"
  afconvert -f WAVE -d LEI16@16000 -c 1 "$OUT/$id.aiff" "$OUT/$id-raw.wav"
  rm "$OUT/$id.aiff"
done
# Rewritten with a bare 44-byte header, the format readWAV expects. `text` is the clean
# reference (what the dictation means), `verbatim_text` what was said.
python3 -I - "$OUT" "$HERE/fillers.tsv" <<'PY'
import csv, json, os, sys, wave
out, table = sys.argv[1], sys.argv[2]
clips = []
for row in csv.DictReader(open(table), delimiter="\t"):
    src = wave.open(f"{out}/{row['id']}-raw.wav", "rb")
    frames = src.readframes(src.getnframes())
    src.close()
    dst = wave.open(f"{out}/clips/{row['id']}.wav", "wb")
    dst.setnchannels(1); dst.setsampwidth(2); dst.setframerate(16000); dst.writeframes(frames); dst.close()
    os.remove(f"{out}/{row['id']}-raw.wav")
    clips.append({"file": f"clips/{row['id']}.wav", "language": row["language"], "text": row["clean"],
                  "verbatim_text": row["spoken"], "category": "fillers"})
json.dump({"clips": clips}, open(f"{out}/manifest.json", "w"), ensure_ascii=False, indent=1)
PY
