#!/usr/bin/env python3
"""
render2.py -- #1101 round 2: scores.json (score2.py) -> the study's markdown tables.

Usage: python3 -I render2.py scores.json reasons.tsv > tables.md
  reasons.tsv: n \t reason (one line per sentence where a keyboard differs from Apple
  or is wrong; written from the decision logs).
"""
import json
import sys
from collections import Counter, defaultdict

ORDER = ["contraction", "lower-i", "missed", "swap", "double", "neighbour", "short", "single-letter",
         "names", "after-name", "after-unknown", "slang", "start", "correct"]


def ok(w):
    return w["outcome"] in ("kept", "fixed")


def right(s):
    return all(ok(w) for w in s["words"]) and not s.get("inserted")


def cell(s):
    bad = [w for w in s["words"] if not ok(w)]
    if not bad and not s.get("inserted"):
        return "✓"
    parts = []
    for w in bad:
        f = w["final"] if w["final"] is not None else "(split/joined)"
        mark = {"broken": "**✗**", "miscorrected": "**≠**", "missed": "·"}[w["outcome"]]
        parts.append(f"{mark} `{w['typed']}`→`{f}`")
    if s.get("inserted"):
        parts.append(f"**+** added `{s['final'].split()[-1]}`")
    return "<br>".join(parts)


def main():
    data = json.load(open(sys.argv[1], encoding="utf-8"))
    reasons = {}
    if len(sys.argv) > 2:
        for line in open(sys.argv[2], encoding="utf-8"):
            if line.strip() and not line.startswith("#"):
                n, r = line.rstrip("\n").split("\t", 1)
                reasons[int(n)] = r
    runs = data["runs"]
    labels = list(runs)
    out = []
    p = out.append

    # Totals
    p("| 120 sentences | " + " | ".join(labels) + " |")
    p("|---|" + "---:|" * len(labels))
    rows = defaultdict(list)
    for label in labels:
        ss = runs[label]
        ws = [w for s in ss for w in s["words"]]
        c = Counter(w["outcome"] for w in ws)
        typed_wrong = sum(1 for w in ws if w["outcome"] in ("fixed", "missed", "miscorrected"))
        typed_right = sum(1 for w in ws if w["outcome"] in ("kept", "broken"))
        n_right = sum(1 for s in ss if right(s))
        right_caps = sum(1 for s in ss if right(s) and all(k["ok"] for k in s["caps"]))
        guard = [s for s in ss if s["cat"] == "correct"]
        rows["**Sentences right** (words; case ignored)"].append(f"**{n_right}**")
        rows["Sentences right, capitals too"].append(str(right_caps))
        rows[f"Words typed wrong ({typed_wrong}): **fixed**"].append(f"**{c['fixed']}**")
        rows["…left as typed"].append(str(c["missed"]))
        rows["…changed to another wrong word (miscorrected)"].append(str(c["miscorrected"]))
        rows[f"Words typed right ({typed_right}): **broken** (false positives)"].append(f"**{c['broken']}**")
        rows["Words added that nobody typed"].append(str(sum(s.get("inserted", 0) for s in ss)))
        rows["**Wrong words in the final text** (incl. added)"].append(
            f"**{c['missed'] + c['miscorrected'] + c['broken'] + sum(s.get('inserted', 0) for s in ss)}**")
        rows["…of which right after a word the typist got wrong (counted apart)"].append(
            str(sum(1 for w in ws if not ok(w) and w["after_typo"])))
        rows["Single letters left as words (`t`, `n`, `f`, `o`; of 4)"].append(
            str(sum(1 for w in ws if w["single_letter"])))
        rows["Guard sentences (typed right) left intact (of 24)"].append(
            str(sum(1 for s in guard if right(s))))
        later = [w for w in ws if w["later"]]
        rows["Words changed after their own space (later correction): right / wrong"].append(
            f"{sum(1 for w in later if ok(w))} / {sum(1 for w in later if not ok(w))}")
        for kind, name, total in (("start", "Capital at sentence start", None), ("I", "Capital `I`, `I'm`, `I'll`, `I'd`", None),
                                  ("name", "Names and brands spelled right (`iPhone`, `Chicago`)", None)):
            ks = [k for s in ss for k in s["caps"] if k["kind"] == kind]
            rows[f"{name}"].append(f"{sum(1 for k in ks if k['ok'])} of {len(ks)}")
    for name, vals in rows.items():
        p(f"| {name} | " + " | ".join(vals) + " |")
    p("")

    # By sentence category
    p("Sentences right, by category (words, case ignored):")
    p("")
    p("| category | sentences | " + " | ".join(labels) + " |")
    p("|---|---:|" + "---:|" * len(labels))
    for cat in ORDER:
        n = sum(1 for s in runs[labels[0]] if s["cat"] == cat)
        vals = [str(sum(1 for s in runs[l] if s["cat"] == cat and right(s))) for l in labels]
        p(f"| {cat} | {n} | " + " | ".join(vals) + " |")
    p("")

    # By word family
    p("Words right, by family (words broken in brackets):")
    p("")
    fams = Counter()
    for s in runs[labels[0]]:
        for w in s["words"]:
            for f in w["families"]:
                fams[f] += 1
    p("| family | words | " + " | ".join(labels) + " |")
    p("|---|---:|" + "---|" * len(labels))
    for fam, n in fams.most_common():
        vals = []
        for l in labels:
            ws = [w for s in runs[l] for w in s["words"] if fam in w["families"]]
            br = sum(1 for w in ws if w["outcome"] == "broken")
            vals.append(f"{sum(1 for w in ws if ok(w))}" + (f" ({br})" if br else ""))
        p(f"| {fam} | {n} | " + " | ".join(vals) + " |")
    p("")

    # Sentence by sentence
    p("Sentence by sentence. ✓ every word right (case ignored); otherwise each wrong word: "
      "· left as typed, **≠** changed to another wrong word, **✗** a word typed right that was changed.")
    p("")
    p("| # | category | typed | expected | " + " | ".join(labels) + " | reason |")
    p("|---:|---|---|---|" + "---|" * len(labels) + "---|")
    for i, row in enumerate(data["corpus"]):
        cells = []
        for l in labels:
            s = next((s for s in runs[l] if s["n"] == row["n"]), None)
            cells.append(cell(s) if s else "n/a")
        p(f"| {row['n']} | {row['cat']} | `{row['typed']}` | {row['intended']} | " + " | ".join(cells)
          + f" | {reasons.get(row['n'], '')} |")
    p("")
    print("\n".join(out))


if __name__ == "__main__":
    main()
