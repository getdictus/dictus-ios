#!/usr/bin/env python3
"""
make_retro_corpus.py -- The #980 replay corpora, from the probes of PR #979 (#980).

Reads docs/research/980-retroactive-correction/corpus-*.tsv and writes, in
tools/keyboard-bench/corpus/, one typo run per probe set (`<name>-typos.txt`, the text the
typist means, and `<name>-typos.keys`, what they type), so make_runs.py types them on the
key centres:

- fr-agrave-typos: the 117 `a` / `à` sentences, typed lowercase without accents, apostrophes
  typed (`a-grave-vs-apple`'s typing);
- fr-retro-typos and en-retro-typos: the French and English probes, typed as written, the
  target word meant as `expected`.

Deterministic: rerunning it rewrites the same files. Then:
    python3 -I tools/keyboard-bench/make_runs.py --corpus tools/keyboard-bench/corpus \
        --out tools/keyboard-bench/runs --langs fr-agrave-typos,fr-retro-typos,en-retro-typos
"""

import os
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "research", "980-retroactive-correction")
OUT = os.path.join(ROOT, "tools", "keyboard-bench", "corpus")


def rows(name):
    with open(os.path.join(SRC, name), encoding="utf-8") as f:
        lines = [line.rstrip("\n") for line in f if line.strip() and not line.startswith("#")]
    return [line.split("\t") for line in lines[1:]]


def fold(text):
    return "".join(c for c in unicodedata.normalize("NFD", text) if not unicodedata.combining(c)).lower()


def write(name, meant, typed):
    with open(os.path.join(OUT, f"{name}.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(meant) + "\n")
    with open(os.path.join(OUT, f"{name}.keys"), "w", encoding="utf-8") as f:
        f.write("\n".join(typed) + "\n")
    print(f"{name}: {len(meant)} sentences")


def main():
    sentences = [r[1] for r in rows("corpus-a-grave.tsv")]
    write("fr-agrave-typos", sentences, [fold(s) for s in sentences])
    for lang in ("fr", "en"):
        meant, typed = [], []
        for _case, sentence, target, expected in rows(f"corpus-{lang}.tsv"):
            words = sentence.split()
            typed.append(sentence)
            words[int(target)] = expected
            meant.append(" ".join(words))
        write(f"{lang}-retro-typos", meant, typed)


if __name__ == "__main__":
    main()
