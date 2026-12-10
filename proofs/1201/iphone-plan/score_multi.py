"""WER (fr, en, ar, ...) or CER (zh, ja) per engine for rows.tsv files, against dictus-test-voices.

usage: score_multi.py <dictus-ios checkout> <dictus-test-voices> <rows.tsv>...
Same normalisation as tools/stt-model-bench/score.py (`tokens` of tools/closing-phrase-bench),
plus: zh and ja scored per character; Arabic diacritics removed and alef forms (أ إ آ ٱ) and ى folded, on both sides.
"""
import csv, importlib.util, json, re, sys
from collections import defaultdict
repo, corpus, paths = sys.argv[1], sys.argv[2], sys.argv[3:]
sp = importlib.util.spec_from_file_location("cp", f"{repo}/tools/closing-phrase-bench/score.py")
m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m)
ref = {c["file"]: c for c in json.load(open(f"{corpus}/manifest.json"))["clips"]}
DIAC = re.compile("[ؐ-ًؚ-ٰٟۖ-ۭـ]")
AR_FOLD = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي"})
def toks(t, lang):
    if lang == "ar": t = DIAC.sub("", t).translate(AR_FOLD)
    return m.tokens(t, "zh" if lang in ("zh", "ja") else lang)
pool = defaultdict(lambda: [0, 0, 0.0, 0.0])
for path in paths:
    for r in csv.DictReader(open(path, encoding="utf-8"), delimiter="\t"):
        if r["pass"] != "warm" or not isinstance(ref.get(r["file"], {}).get("text"), str): continue
        lang = ref[r["file"]]["language"]
        e, _, n = m.align(toks(ref[r["file"]]["text"], lang), toks(r["text"], lang))
        k = (r["engine"], lang); pool[k][0] += e; pool[k][1] += n
        pool[k][2] += float(r["audio_s"] or 0); pool[k][3] += float(r["seconds"] or 0)
print("| engine | language | metric | errors / tokens | rate | x real time |")
print("|---|---|---|---|---|---|")
for (eng, lang), (e, n, a, s) in sorted(pool.items()):
    print(f"| {eng} | {lang} | {'CER' if lang in ('zh','ja') else 'WER'} | {e} / {n} | {100*e/n:.1f} % | {a/s:.1f} |" if s else f"| {eng} | {lang} | {'CER' if lang in ('zh','ja') else 'WER'} | {e} / {n} | {100*e/n:.1f} % | — |")
