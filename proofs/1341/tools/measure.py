#!/usr/bin/env python3
"""measure.py <slug>...: keycaps of each letters capture (keyscan, ±0.5 pt) matched to the
accessibility keys, plus the page's key labels, into run/<slug>/measure.txt."""
import json, os, re, subprocess, sys
S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for slug in sys.argv[1:]:
    O = f"{S}/run/{slug}"; out = []
    for pose in ("portrait", "landscape"):
        for page in ("letters", "shift", "123", "symbols"):
            f = f"{O}/{pose}-{page}"
            if not os.path.exists(f + ".json"): out.append(f"### {pose} {page}: no capture"); continue
            d = json.load(open(f + ".json")); st = next(k["text"] for k in d["keys"] if k["label"] == "STATE")
            kb = re.search(r"kb=(-?\d+),(-?\d+),(\d+)x(\d+)", st); W, H = map(int, d["screen"]); top = int(kb[2])
            keys = [k for k in d["keys"] if "y" in k and k["y"] > top + 40 and k["w"] < W * .6 and k["h"] > 40 and k["label"].strip() and "Padding" not in k["label"]]
            rows = {}
            for k in keys: rows.setdefault(round(k["y"]), []).append(k)
            out.append(f"### {pose} {page}: screen {W}x{H} pt, keyboard frame {kb[3]}x{kb[4]}")
            for y in sorted(rows): out.append("labels: " + "  ".join(k["label"] for k in sorted(rows[y], key=lambda k: k["x"])))
            if page == "letters":
                first = min(rows)
                sc = subprocess.run([f"{S}/bin/keyscan", f + ".png", "2", str(first - 6), str(H), "3"], capture_output=True, text=True).stdout.splitlines()[1:]
                out += sc
    open(f"{O}/measure.txt", "w").write("\n".join(out) + "\n"); print("=====", slug); print("\n".join(out))
