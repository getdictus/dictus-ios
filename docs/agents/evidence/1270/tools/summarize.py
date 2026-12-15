#!/usr/bin/env python3
"""Tables for the #1089 study from results/*.json. summarize.py <label> [<label> ...]"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(HERE, "results")


def load(label, name):
    p = os.path.join(R, f"{label}-{name}.json")
    return json.load(open(p)) if os.path.exists(p) else None


def validation(labels):
    print("## Validation (finger held on r/t, then lifted)\n")
    print("| keyboard | typed while held | typed after lift |")
    print("|---|---|---|")
    for lb in labels:
        d = load(lb, "validation")
        if not d:
            continue
        held = sum(1 for r in d if r["while_held"])
        lift = sum(1 for r in d if r["after_lift"].lower() == r["key"])
        print(f"| {lb} | {held}/{len(d)} | {lift}/{len(d)} |")
    print()


def two_fingers(labels):
    print("## Two fingers down and up together on e and r\n")
    print("| keyboard | outcomes |")
    print("|---|---|")
    for lb in labels:
        d = load(lb, "two-fingers")
        if not d:
            continue
        c = Counter(r["typed"].lower() or "∅" for r in d)
        print(f"| {lb} | " + ", ".join(f"`{k}` {v}" for k, v in c.most_common()) + f" (n={len(d)}) |")
    print()


def bursts(labels):
    print("## Bursts (14 taps per trial, 20 trials = 280 taps per row)\n")
    print("| keyboard | pattern | target rate | measured rate | lost | doubled | extra | wrong |")
    print("|---|---|---|---|---|---|---|---|")
    for lb in labels:
        d = load(lb, "bursts")
        if not d:
            continue
        for e in d:
            t = e["totals"]
            rate = e.get("journal_rate") or e["batch_rate"]
            src = "journal" if e.get("journal_rate") else "batch"
            print(f"| {lb} | {e['pattern']} | {e['rate_target']}/s | {rate}/s ({src}) | {t['lost']} | {t['doubled']} |"
                  f" {t['extra']} | {t['wrong']} |")
    print()


def classify_border(rows):
    """Border sweeps: per row, taps that typed nothing, and where the key switches."""
    per_row = defaultdict(Counter)
    dead = []
    for r in rows:
        m = re.match(r"r(\d) (\w)\|(\w) ([+-][\d.]+)", r["probe"])
        row, left, right, d = m.group(1), m.group(2), m.group(3), float(m.group(4))
        t = r["typed"].lower()
        kind = "left" if t == left else "right" if t == right else "nothing" if t == "" else "other"
        per_row[row][kind] += 1
        if kind in ("nothing", "other"):
            dead.append((r["probe"], r["x"], t))
    return per_row, dead


def zones(labels):
    for which in ("borders", "rows", "top", "bottom", "edges"):
        print(f"## Zones: {which}\n")
        for lb in labels:
            d = load(lb, f"zones-{which}")
            if not d:
                continue
            if which == "borders":
                per_row, dead = classify_border(d)
                for row in sorted(per_row):
                    c = per_row[row]
                    print(f"- {lb} row {row}: {sum(c.values())} taps within ±2 pt of a border: "
                          f"left key {c['left']}, right key {c['right']}, nothing {c['nothing']}, other {c['other']}")
                for p in dead:
                    print(f"  - typed {p[2]!r} at {p[0]} (x {p[1]})")
            elif which == "rows":
                # One line per column: what each tap typed, upper row (U), lower row (L),
                # nothing (.) or other (?), from the top of the sweep down. Offsets are from
                # the middle of the drawn gap between the two rows of keycaps (Apple's AX
                # boundary is 4.5 pt below it; Dictus probes are moved by YOFF to match).
                rowsets = {"1": "azertyuiop", "2": "qsdfghjklm", "3": "wxcvbn´'"}
                cols = defaultdict(list)
                for r in d:
                    m = re.match(r"rows (\d)\|(\d) (\w) ([+-][\d.]+)", r["probe"])
                    top, bottom, col, off = m.group(1), m.group(2), m.group(3), float(m.group(4))
                    t = r["typed"].lower()
                    k = "U" if len(t) == 1 and t in rowsets[top] else "L" if len(t) == 1 and t in rowsets[bottom] \
                        else "." if t == "" else "?"
                    cols[(top, bottom, col)].append((off + 4.5, k))
                for (top, bottom, col), v in cols.items():
                    v.sort()
                    first_l = next((o for o, k in v if k == "L"), None)
                    print(f"- {lb} rows {top}|{bottom} column {col} ({v[0][0]:+.1f} to {v[-1][0]:+.1f} pt): "
                          f"`{''.join(k for _, k in v)}`; lower row from {first_l:+.1f} pt" if first_l is not None else
                          f"- {lb} rows {top}|{bottom} column {col}: `{''.join(k for _, k in v)}`")
            else:
                groups = defaultdict(Counter)
                for r in d:
                    parts = r["probe"].split()
                    group = " ".join(parts[:-1])
                    want = parts[-1]
                    t = r["typed"]
                    if t.lower() == want:
                        k = "key"
                    elif t == "":
                        k = "nothing"
                    elif t == " ":
                        k = "space"
                    else:
                        k = f"'{t.lower()}'"
                    groups[group][k] += 1
                for g, c in groups.items():
                    print(f"- {lb} {g}: " + ", ".join(f"{k} {v}" for k, v in c.most_common()))
            print()


if __name__ == "__main__":
    labels = sys.argv[1:]
    validation(labels)
    two_fingers(labels)
    bursts(labels)
    zones(labels)
