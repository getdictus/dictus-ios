#!/usr/bin/env python3
"""
compare.py -- The #1261 bench configurations side by side.

    python3 -I docs/research/1261-rare-verb-forms/compare.py <bench dir> <config> [<config> ...]

<bench dir>/<config>/<run>.md is the report `tools/keyboard-bench/run.sh` printed and
<bench dir>/<config>/<run>/commits.tsv its per-word rows (the layout `matrix.sh` writes).
Prints, per run and language, the autocorrect table of every configuration, the engine
time per keystroke, then every word whose final text differs from the first configuration.
Words from the private runs (`s1`, `s2`) are counted, never printed.
"""

import csv
import os
import sys

PRIVATE = {"s1", "s2"}


def table(md, header_start):
    rows, on = [], False
    for line in open(md, encoding="utf-8"):
        if line.startswith(header_start):
            on = True
            continue
        if on:
            if not line.startswith("|"):
                if rows:
                    break
                continue
            if line.startswith("|---"):
                continue
            rows.append([c.strip().strip("*") for c in line.strip().strip("|").split("|")])
    return rows


def commits(path):
    out = {}
    if not os.path.exists(path):
        return out
    with open(path, encoding="utf-8") as f:
        reader = csv.reader(f, delimiter="\t")
        header = next(reader)
        idx = {h: i for i, h in enumerate(header)}
        count = {}
        for row in reader:
            key = (row[idx["lang"]], row[idx["sentence"]])
            n = count.get(key, 0)
            count[key] = n + 1
            out[key + (n,)] = (row[idx["intended"]], row[idx["typed"]], row[idx["final"]])
    return out


def main():
    base, configs = sys.argv[1], sys.argv[2:]
    runs = sorted({f[:-3] for c in configs for f in os.listdir(os.path.join(base, c)) if f.endswith(".md")})
    for run in runs:
        print(f"\n## {run}\n")
        print("| config | lang | words | kept | fixed | broken | missed (accent) | miscorrected |")
        print("|---|---|---:|---:|---:|---:|---:|---:|")
        for c in configs:
            md = os.path.join(base, c, f"{run}.md")
            if not os.path.exists(md):
                continue
            for r in table(md, "| lang | words | typed right, kept"):
                print(f"| {c} | {r[0]} | {r[1]} | {r[2]} | {r[3]} | {r[4]} | {r[5]} ({r[6]}) | {r[7]} |")
        print("\n| config | lang | key | p50 | p95 |")
        print("|---|---|---|---:|---:|")
        for c in configs:
            md = os.path.join(base, c, f"{run}.md")
            if not os.path.exists(md):
                continue
            for r in table(md, "| lang | key | taps | p50"):
                print(f"| {c} | {r[0]} | {r[1]} | {r[3]} | {r[4]} |")
        ref = commits(os.path.join(base, configs[0], run, "commits.tsv"))
        for c in configs[1:]:
            other = commits(os.path.join(base, c, run, "commits.tsv"))
            changed = [(k, ref[k], other[k]) for k in ref if k in other and ref[k][2] != other[k][2]]
            print(f"\n{configs[0]} -> {c}: {len(changed)} words changed")
            if run in PRIVATE:
                good = sum(1 for _, a, b in changed if b[2].lower() == b[0].lower())
                bad = sum(1 for _, a, b in changed if a[2].lower() == a[0].lower())
                print(f"(private run: {good} now right, {bad} were right before; words not printed)")
                continue
            for k, a, b in changed:
                mark = "+" if b[2].lower() == b[0].lower() else ("-" if a[2].lower() == a[0].lower() else "~")
                print(f"  {mark} {k[0]} s{k[1]}: intended `{a[0]}` typed `{a[1]}`: `{a[2]}` -> `{b[2]}`")


if __name__ == "__main__":
    main()
