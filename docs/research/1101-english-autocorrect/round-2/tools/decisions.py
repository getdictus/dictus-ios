#!/usr/bin/env python3
"""decisions.py -- for every wrong word of a Dictus run, the journal's WORD/WHY lines (#1101 round 2).
Usage: decisions.py scores.json label journal.log"""
import json, re, sys
scores, label, log = sys.argv[1], sys.argv[2], sys.argv[3]
sentences, cur = [], None
for line in open(log, encoding="utf-8"):
    if "TJ FIELD" in line:
        cur = []; sentences.append(cur); continue
    if cur is not None and (" TJ WORD " in line or " TJ WHY " in line) and "MIRROR" not in line and "APPLY-" not in line and "APPLIED" not in line:
        cur.append(line.split("<keyboard> ", 1)[-1].rstrip())
data = json.load(open(scores, encoding="utf-8"))
print(f"## {label}\n")
for s in data["runs"][label]:
    bad = [w for w in s["words"] if w["outcome"] not in ("kept", "fixed")]
    if not bad: continue
    lines = sentences[s["n"] - 1]
    words = [l for l in lines if l.startswith("TJ WORD")]
    for w in bad:
        print(f"- **{s['n']}** `{w['typed']}` → `{w['final']}` (meant {w['meant']}, {w['outcome']})")
        if w["j"] < len(words):
            num = re.search(r"#(\d+)", words[w["j"]]).group(1)
            for l in lines:
                if f"#{num} " in l: print(f"    {l[:400]}")
        print()
