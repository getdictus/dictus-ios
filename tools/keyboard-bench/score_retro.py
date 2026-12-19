#!/usr/bin/env python3
"""
score_retro.py -- The #980 replay table: each probe of PR #979, before and after.

Usage:
    python3 -I tools/keyboard-bench/score_retro.py --before <out dir> --after <out dir>

Both directories hold a replay of the runs make_retro_corpus.py writes (fr-agrave-typos,
fr-retro-typos, en-retro-typos), `before` with the switch off and `after` with
`run.sh --retroactive`. A scored word is final once the replay ends: a word the next one
revised carries its revised text in commits.tsv.

For each corpus and case: the scored words, how many are right before and after, how many
the change fixed and how many it broke. The `a` / `à` corpus scores every `a` or `à`, alone or
after an elision, and says apart the ones that must stay `a`.
"""

import argparse
import csv
import os
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "research", "980-retroactive-correction")


def rows(name):
    with open(os.path.join(SRC, name), encoding="utf-8") as f:
        lines = [line.rstrip("\n") for line in f if line.strip() and not line.startswith("#")]
    return [line.split("\t") for line in lines[1:]]


def fold(text):
    return "".join(c for c in unicodedata.normalize("NFD", text) if not unicodedata.combining(c))


def norm(word):
    return (word or "").replace("’", "'").lower()


def commits(directory, run):
    out = {}
    with open(os.path.join(directory, "commits.tsv"), encoding="utf-8") as f:
        for r in csv.DictReader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
            if r["lang"] == run:
                out.setdefault(int(r["sentence"]), []).append(r["final"])
    if not out:
        raise SystemExit(f"{directory}/commits.tsv has no run {run}")
    return out


def tokens():
    """(corpus, case, sentence index, word index, expected, sentence)."""
    for s, (case, sentence) in enumerate(rows("corpus-a-grave.tsv")):
        for j, word in enumerate(sentence.split()):
            f = fold(word).lower()
            if f == "a" or f.endswith("'a"):
                stays = not norm(word).endswith("à")
                yield "fr-agrave-typos", ("must stay a" if stays else "must become à") + f" / {case}", s, j, norm(word), sentence
    for lang in ("fr", "en"):
        for s, (case, sentence, target, expected) in enumerate(rows(f"corpus-{lang}.tsv")):
            yield f"{lang}-retro-typos", f"{case}: {sentence}", s, int(target), norm(expected), sentence


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--before", required=True)
    parser.add_argument("--after", required=True)
    args = parser.parse_args()
    cache = {}

    def final(directory, run, s, j):
        key = (directory, run)
        if key not in cache:
            cache[key] = commits(directory, run)
        words = cache[key].get(s, [])
        return norm(words[j]) if j < len(words) else "?"

    table = {}
    changed = []
    for run, case, s, j, expected, sentence in tokens():
        b, a = final(args.before, run, s, j), final(args.after, run, s, j)
        t = table.setdefault((run, case), [0, 0, 0, 0, 0])
        t[0] += 1
        t[1] += b == expected
        t[2] += a == expected
        t[3] += b != expected and a == expected
        t[4] += b == expected and a != expected
        if a != b:
            changed.append(f"| {run} | {sentence} | `{expected}` | `{b}` | `{a}` | {'fixed' if a == expected else 'broken' if b == expected else 'still wrong'} |")

    for run in ("fr-agrave-typos", "fr-retro-typos", "en-retro-typos"):
        print(f"\n### {run}\n")
        print("| case | scored | right before | right after | fixed | broken |")
        print("|---|---:|---:|---:|---:|---:|")
        total = [0, 0, 0, 0, 0]
        for (r, case), t in sorted(table.items()):
            if r != run:
                continue
            print(f"| {case} | {t[0]} | {t[1]} | {t[2]} | {t[3]} | {t[4]} |")
            total = [x + y for x, y in zip(total, t)]
        print(f"| **total** | {total[0]} | {total[1]} | {total[2]} | **{total[3]}** | **{total[4]}** |")
        if run == "fr-agrave-typos":
            stay = [0, 0, 0, 0, 0]
            for (r, case), t in table.items():
                if r == run and case.startswith("must stay a"):
                    stay = [x + y for x, y in zip(stay, t)]
            print(f"\n`a` tokens that must stay `a`: {stay[0]} scored, {stay[2]} right after, **{stay[4]} broken**.")
    print("\n### Every scored word the change moved\n")
    print("| run | sentence | expected | before | after | |")
    print("|---|---|---|---|---|---|")
    for line in changed:
        print(line)


if __name__ == "__main__":
    main()
