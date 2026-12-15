#!/usr/bin/env python3
"""tapel.py <udid> id|label <value> [dx]: physical tap at the first matching element's centre (or x+w-dx)."""
import json, subprocess, sys, time
udid, kind, value = sys.argv[1:4]; dx = float(sys.argv[4]) if len(sys.argv) > 4 else None
key = "AXUniqueId" if kind == "id" else "AXLabel"
for attempt in range(10):
    d = json.loads(subprocess.run(["axe", "describe-ui", "--udid", udid], capture_output=True, text=True).stdout or "[]")
    found = []
    def w(n):
        if n.get(key) == value and n.get("frame"): found.append(n["frame"])
        for c in n.get("children", []): w(c)
    for n in (d if isinstance(d, list) else [d]): w(n)
    if found:
        f = found[0]
        x = f["x"] + f["width"] - dx if dx is not None else f["x"] + f["width"] / 2
        y = f["y"] + f["height"] / 2
        subprocess.run(["axe", "tap", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--tap-style", "physical", "--udid", udid], check=True, capture_output=True)
        print(f"tapped {value} at {x:.1f},{y:.1f}"); sys.exit(0)
    time.sleep(1)
sys.exit(f"not found: {kind} {value}")
