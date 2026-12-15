"""Re-score a load run whose title reads came back empty for a run of trials (#1089 fix runs).

Rappels' accessibility tree returned the title empty from trial 1 to 12, so clear_title sent no
backspace and the text kept growing; trial 13 read it whole. This checks that the long title is
exactly the rest of trial 0's sentence followed by trials 1 to 13, letter for letter.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import study

for label in sys.argv[1:]:
    rows = json.load(open(os.path.join(os.path.dirname(study.__file__), "..", "results", f"{label}-load.json")))["rows"]
    long_ = [i for i, r in enumerate(rows) if r["score"]["typed"] > 200]
    first = next(i for i, r in enumerate(rows) if r["score"]["lost"])
    k = long_[0]
    head = study.strip(rows[first]["typed"]).replace(" ", "")
    expected = rows[first]["sentence"].replace(" ", "")[len(head):] + "".join(
        rows[i]["sentence"].replace(" ", "") for i in range(first + 1, k + 1))
    got = study.strip(rows[k]["typed"]).replace(" ", "")
    s = study.score(expected, got)
    clean = [r["score"] for i, r in enumerate(rows) if i < first or i > k]
    total = {key: s[key] + sum(c[key] for c in clean) for key in ("expected", "lost", "doubled", "extra", "wrong")}
    total["expected"] += len(head)
    print(f"{label}: trials {first}-{k} read as one title: {s}; whole run: {total}")
