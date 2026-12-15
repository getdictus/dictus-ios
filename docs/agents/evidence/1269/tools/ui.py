#!/usr/bin/env python3
"""Print a compact accessibility tree: ui.py <udid> [filter-substring]"""
import json, subprocess, sys
udid = sys.argv[1]; flt = sys.argv[2] if len(sys.argv) > 2 else None
d = json.loads(subprocess.run(["axe", "describe-ui", "--udid", udid], capture_output=True, text=True, check=True).stdout)
def w(n, depth=0):
    l = n.get("AXLabel"); t = n.get("type"); f = n.get("frame"); v = n.get("AXValue")
    line = f"{t} {l!r} val={v!r} id={n.get('AXUniqueId')} {f and {k: round(x, 1) for k, x in f.items()}}"
    if (l or v or t in ("Button", "TextField")) and (not flt or flt in line): print("  " * min(depth, 6), line)
    for c in n.get("children", []): w(c, depth + 1)
for n in (d if isinstance(d, list) else [d]): w(n)
