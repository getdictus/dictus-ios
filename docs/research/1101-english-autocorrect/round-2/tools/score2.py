#!/usr/bin/env python3
"""
score2.py -- #1101 round 2: every keyboard on the same 120 held-out English sentences.

Reads corpus/sentences.tsv (n, category, intended, typed, slips) and one texts file per
keyboard (the bench's texts.tsv: lang, sentence, intended, final; or the Apple runner's
apple.tsv: sentence, final, after-each-space), optionally a commits.tsv for Dictus (what
each space committed, to see a word changed later), and writes JSON with every word's
outcome, which render2.py turns into the tables.

Each intended word gets one outcome, compared without case, with ’ read as ' and
end punctuation dropped:

  typed right  -> kept | BROKEN (changed to anything else: a false positive)
  typed wrong  -> fixed | missed (left as typed) | MISCORRECTED (changed, still wrong)

and two flags: `later` (the word was changed after its own space, by a later word) and
`after_typo` (the previous word was typed wrong: the keyboard's context was the typist's
error, counted apart). Capitals are scored on their own: sentence start, I / I'm / I'll /
I'd, and every name or brand's exact spelling.

Usage: python3 -I score2.py --corpus corpus/sentences.tsv --out scores.json \
          --run "A Apple=apple:out/apple.tsv" --run "C develop=bench:out/x/texts.tsv:out/x/commits.tsv" ...
"""
import argparse
import csv
import difflib
import json

SLANG = {"gonna", "wanna", "gotta", "lol", "tbh", "idk", "omg", "ngl", "u", "k", "ok", "okay", "brb", "bet"}
# Contractions typed without their apostrophe that are English words too.
REAL_WORD_CONTRACTION = {"ill", "its", "were", "well", "id", "wont", "lets", "cant", "shell", "hell", "shed", "wed"}
I_FORMS = {"i", "i'm", "i'll", "i'd", "i've"}
# Spellings accepted for what the typist meant, though the word count differs: Apple writes
# `air fryer` for `airfryer`, the dictionary spelling. Applied to the final text and to the
# texts after each space before aligning, so the split is scored as the word meant.
ACCEPT = {83: [("air fryer", "airfryer"), ("Air fryer", "airfryer")]}


def norm(w):
    return w.lower().replace("’", "'").replace("‘", "'").strip(".,!?;:")


def read_corpus(path):
    rows = []
    with open(path, encoding="utf-8") as f:
        next(f)
        for line in f:
            n, cat, intended, typed, slips = (line.rstrip("\n").split("\t") + [""])[:5]
            rows.append(dict(n=int(n), cat=cat, intended=intended.split(), typed=typed.split(),
                             slips=dict(s.split(":") for s in slips.split())))
    return rows


def read_bench(path):
    with open(path, encoding="utf-8", newline="") as f:
        return {int(r["sentence"]): r["final"] for r in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE)}


def read_apple(path):
    finals, steps = {}, {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            p = line.rstrip("\n").split("\t")
            if len(p) < 2:
                continue
            finals[int(p[0])] = p[1]
            steps[int(p[0])] = [x.strip() for x in p[2].split(" || ")] if len(p) > 2 else []
    return finals, steps


def read_commits(path):
    """For each sentence, the words each space committed, in order."""
    out = {}
    with open(path, encoding="utf-8", newline="") as f:
        for r in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
            out.setdefault(int(r["sentence"]), []).append(r["final"])
    return out


def align(typed, final):
    """For each typed word, the final word it became, or None inside a join or split."""
    out = [None] * len(typed)
    sm = difflib.SequenceMatcher(a=[norm(w) for w in typed], b=[norm(w) for w in final], autojunk=False)
    for op, a0, a1, b0, b1 in sm.get_opcodes():
        if op == "equal" or (op == "replace" and a1 - a0 == b1 - b0):
            for k in range(a1 - a0):
                out[a0 + k] = final[b0 + k]
    return out


def is_name(word, j):
    w = word.replace("’", "'")
    if norm(w) in I_FORMS:
        return False
    if j == 0:
        return any(c.isupper() for c in w[1:])
    return any(c.isupper() for c in w)


def families(row, j):
    m, g = norm(row["intended"][j]), norm(row["typed"][j])
    code = row["slips"].get(g)
    fam = []
    if code == "A":
        fam.append("contraction, also a word (its, ill, were, well, id, wont, lets, shell)"
                   if g in REAL_WORD_CONTRACTION else "contraction, not a word (dont, im, youre...)")
    elif code:
        fam.append({"O": "missed letter", "X": "swapped letters", "D": "double letter",
                    "N": "neighbour key", "L": "short word left with one letter"}[code])
        if len(m) <= 3 and code != "L":
            fam.append("short word (3 letters or less) with a slip")
    elif g in REAL_WORD_CONTRACTION and m == g:
        fam.append("real word that looks like a contraction (must stay)")
    if is_name(row["intended"][j], j):
        fam.append("name or brand")
    if m in SLANG:
        fam.append("slang")
    if j == 0:
        fam.append("sentence start")
    if j > 0 and is_name(row["intended"][j - 1], j - 1) and code:
        fam.append("slip right after a name")
    if row["cat"] == "after-unknown" and code:
        fam.append("slip right after an unknown word")
    if not code and row["cat"] == "correct":
        fam.append("word of a sentence typed right")
    return fam


def accepted(n, text):
    for a, b in ACCEPT.get(n, []):
        text = text.replace(a, b)
    return text


def score(row, final_text, committed=None):
    final = accepted(row["n"], final_text).split()
    got = align(row["typed"], final)
    words = []
    for j, (meant, typed) in enumerate(zip(row["intended"], row["typed"])):
        m, t = norm(meant), norm(typed)
        f = got[j]
        wrong_typed = m != t
        fn = norm(f) if f is not None else None
        if wrong_typed:
            outcome = "fixed" if fn == m else ("missed" if fn == t else "miscorrected")
        else:
            outcome = "kept" if fn == m else "broken"
        prev_wrong = j > 0 and norm(row["intended"][j - 1]) != norm(row["typed"][j - 1])
        later = False
        if committed is not None and j < len(committed) and f is not None:
            later = norm(committed[j]) != fn
        words.append(dict(j=j, meant=meant, typed=typed, final=f, outcome=outcome, later=later,
                          after_typo=prev_wrong, single_letter=(row["slips"].get(t) == "L" and fn == t),
                          families=families(row, j)))
    # Capitals: sentence start, the pronoun, names.
    caps = []
    if final:
        first = final[0]
        if row["intended"][0][0].isupper() and norm(row["intended"][0]) not in I_FORMS:
            caps.append(dict(kind="start", ok=first[:1].isupper(), meant=row["intended"][0], final=first))
    for w in words:
        if w["final"] is None:
            continue
        if norm(w["meant"]) in I_FORMS:
            caps.append(dict(kind="I", ok=w["final"][:1] == "I", meant=w["meant"], final=w["final"]))
        elif is_name(w["meant"], w["j"]):
            ok = w["final"].replace("’", "'").strip(".,!?") == w["meant"].replace("’", "'")
            caps.append(dict(kind="name", ok=ok, meant=w["meant"], final=w["final"]))
    # A word the keyboard added that nobody typed (Apple's inline prediction taken by the space).
    inserted = max(0, len(final) - len(row["typed"]))
    return dict(n=row["n"], cat=row["cat"], final=final_text, words=words, caps=caps, inserted=inserted)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--run", action="append", required=True, help='"label=kind:texts[:commits]"')
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    corpus = read_corpus(args.corpus)
    result = {"corpus": [dict(n=r["n"], cat=r["cat"], intended=" ".join(r["intended"]),
                              typed=" ".join(r["typed"]), slips=r["slips"]) for r in corpus], "runs": {}}
    for spec in args.run:
        label, rest = spec.split("=", 1)
        kind, *paths = rest.split(":")
        if kind == "apple":
            finals, steps = read_apple(paths[0])
            committed = {}
            for s, snaps in steps.items():
                # After the k-th space the field holds the first k+1 words: the k-th one as committed.
                snaps = [accepted(s + 1, x) for x in snaps]
                committed[s] = [snap.split()[k] if len(snap.split()) > k else "" for k, snap in enumerate(snaps)]
        else:
            finals = read_bench(paths[0])
            committed = read_commits(paths[1]) if len(paths) > 1 else {}
        sentences = []
        for i, row in enumerate(corpus):
            if i not in finals:
                continue
            sentences.append(score(row, finals[i], committed.get(i)))
        result["runs"][label] = sentences
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=1)
    for label, sentences in result["runs"].items():
        ws = [w for s in sentences for w in s["words"]]
        from collections import Counter
        c = Counter(w["outcome"] for w in ws)
        right = sum(1 for s in sentences if all(w["outcome"] in ("kept", "fixed") for w in s["words"]) and not s["inserted"])
        print(f"{label:32s} sentences {len(sentences)} right {right}  {dict(c)}")


if __name__ == "__main__":
    main()
