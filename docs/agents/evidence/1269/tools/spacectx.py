#!/usr/bin/env python3
"""Apple's space-bar zone above its keycap, with text before the caret: `spacectx.py <label> <prefix>`.
For each offset, 2 taps on each of x c v b n; the prefix is typed again before every tap."""
import json, os, sys, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kb, study  # noqa: E402

label, prefix = sys.argv[1], sys.argv[2]
rows = []
for d in (-14, -12, -10, -8, -6, -4):
    for rep in range(2):
        for c in "xcvbn":
            kb.clear_title()
            kb.batch([s for ch in prefix for s in (f"touch -x {study.centre(ch)[0]:.2f} -y {study.centre(ch)[1]:.2f} --down",
                                                     f"touch -x {study.centre(ch)[0]:.2f} -y {study.centre(ch)[1]:.2f} --up")])
            before, _ = kb.stable_title(min_wait=1.0, quiet=0.8)
            after, added = study.tap_and_read(study.centre(c)[0], study.ROW_Y[3][1] + d, before)
            rows.append({"offset": d, "key": c, "before": before, "typed": added})
study.save(label, f"spacectx-{prefix}", rows)
c = collections.defaultdict(collections.Counter)
for r in rows:
    t = r["typed"]
    c[r["offset"]]["space" if t.startswith(" ") or t == " " else "key" if t.lower() == r["key"] else repr(t)] += 1
for d in sorted(c):
    print(d, dict(c[d]))
