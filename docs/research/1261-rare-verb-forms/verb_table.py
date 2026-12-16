#!/usr/bin/env python3
"""
verb_table.py -- The fr-1261 run as a verb x form table, one keyboard per cell line.

    python3 -I docs/research/1261-rare-verb-forms/verb_table.py <label>=<commits.tsv> [...]

Each cell is what each keyboard wrote for the form, in the order given; a word written
as meant is plain, any other is in bold. The run types each form after an invented
context (see make_run.py), which the table leaves out.
"""

import csv
import sys

FORMS = ["e", "es", "ez", "er", "ee → ée", "ees → ées", "é (accent key)"]


def finals(path):
    out = {}
    with open(path, encoding="utf-8") as f:
        for row in csv.DictReader(f, delimiter="\t"):
            if row["lang"] != "fr-1261":
                continue
            out.setdefault(int(row["sentence"]), []).append((row["intended"], row["typed"], row["final"]))
    return out


def main():
    configs = [a.split("=", 1) for a in sys.argv[1:]]
    data = [(label, finals(path)) for label, path in configs]
    sentences = sorted(data[0][1])
    verbs = (len(sentences) - 3) // 7
    labels = " / ".join(label for label, _ in data)
    print(f"Each cell: {labels}.\n")
    print("| verb | " + " | ".join(FORMS) + " |")
    print("|---|" + "---|" * len(FORMS))
    for v in range(verbs):
        cells = []
        verb = None
        for f in range(7):
            s = v * 7 + f
            words = []
            for _, d in data:
                intended, typed, final = d[s][-1]
                words.append(final.lower() if final.lower() == intended.lower() else f"**{final.lower()}**")
            if f == 3:
                verb = data[0][1][s][-1][0]
            cells.append(" / ".join(words))
        print(f"| {verb} | " + " | ".join(cells) + " |")
    print("\nThe issue's words alone, at a sentence start:\n")
    print("| typed | " + " | ".join(label for label, _ in data) + " |")
    print("|---|" + "---|" * len(data))
    for s in sentences[-3:]:
        intended, typed, _ = data[0][1][s][-1]
        row = []
        for _, d in data:
            final = d[s][-1][2]
            row.append(final if final.lower() == intended.lower() else f"**{final}**")
        print(f"| `{typed.lower()}` (meant `{intended}`) | " + " | ".join(row) + " |")


if __name__ == "__main__":
    main()
