#!/usr/bin/env python3
"""gen.py <kind> <sx> <sy> <out.json> [extra]: writes a probe script of space-bar gestures.

Every trackpad gesture holds the space bar still `hold` seconds, then slides linearly
(the 22/11 demo.sh shape: axe drag --hold 0.7 --duration d)."""
import json
import sys

kind, sx, sy, out = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
extra = json.loads(sys.argv[5]) if len(sys.argv) > 5 else {}


def drag(name, dx, dy, dur, hold=0.7, settle=1.0):
    """XCTest's press-and-drag: hold still `hold` s, then slide at a constant speed."""
    v = max(1.0, (dx * dx + dy * dy) ** 0.5 / dur)
    return {"op": "pdrag", "name": name, "settle": settle, "x": sx, "y": sy, "dx": dx, "dy": dy,
            "hold": hold, "v": round(v, 1), "end": 0.1}


def tap(name, x, y, settle=0.8):
    return {"op": "tap", "name": name, "x": x, "y": y, "settle": settle}


steps = []
end = extra.get("end")  # where a tap puts the caret at the end of the text
if kind == "six":  # the 22/11 script, unchanged
    steps += [tap("caret-end", *end), {"op": "shot", "name": "g0-start"}]
    steps += [drag("g1-left100-slow", -100, 0, 1.2), drag("g2-up45", 0, -45, 1.0),
              drag("g3-up25", 0, -25, 1.0), drag("g4-right120-flick", 120, 0, 0.15),
              drag("g5-down70", 0, 70, 1.0), drag("g6-diag-upleft", -60, -30, 1.0)]
elif kind == "hold":  # how long a still hold starts the trackpad
    for h in [0.20, 0.25, 0.30, 0.35, 0.40, 0.50]:
        steps += [tap(f"reset-{h}", *end), drag(f"hold-{h:.2f}", -60, 0, 0.5, hold=h)]
    for (n, dx, dur) in [("tapdrift-12", -12, 0.10), ("tapdrift-24", -24, 0.12), ("tapdrift-40", -40, 0.15)]:
        steps += [tap(f"reset-{n}", *end), drag(n, dx, 0, dur, hold=0.0)]
elif kind == "speed":  # 80 pt right at four speeds, from the start of line 2
    start = extra["start"]
    for v in [150, 400, 1000, 2000]:
        steps += [tap(f"reset-{v}", *start), drag(f"right80-{v}", 80, 0, 80 / v)]
    for v in [150, 1000]:
        steps += [tap(f"reset-up-{v}", *end), drag(f"up60-{v}", 0, -60, 60 / v)]
elif kind == "edges":  # past the text's first and last line, and along past a line's ends
    steps += [tap("caret-end", *end), drag("up200", 0, -200, 1.5), drag("left300", -300, 0, 2.0),
              drag("down200", 0, 200, 1.5), drag("right300", 300, 0, 2.0)]
elif kind == "oneline":  # a one-line field
    steps += [tap("caret-end", *end), {"op": "shot", "name": "o0-start"},
              drag("o1-left100-slow", -100, 0, 1.2), drag("o2-up40", 0, -40, 1.0),
              drag("o3-down40", 0, 40, 1.0), drag("o4-left400", -400, 0, 2.5),
              drag("o5-right150-flick", 150, 0, 0.15), drag("o6-right600", 600, 0, 3.0)]
elif kind == "second":  # a second finger while the trackpad is on
    k = extra["key"]  # a letter key for the second finger
    steps += [tap("caret-end", *end)]
    # 2a: second finger taps (80 ms) at 1.4 s, first finger then goes on 60 pt left.
    steps += [{"op": "gesture", "name": "sel-tap", "settle": 1.0, "fingers": [
        {"pts": [[0, sx, sy], [0.7, sx, sy], [1.2, sx - 40, sy], [1.6, sx - 40, sy], [2.4, sx - 100, sy], [2.6, sx - 100, sy]]},
        {"pts": [[1.35, k[0], k[1]], [1.43, k[0], k[1]]]}]}]
    steps += [tap("caret-end-2", *end)]
    # 2b: second finger held down from 1.3 s while the first moves on.
    steps += [{"op": "gesture", "name": "sel-hold", "settle": 1.0, "fingers": [
        {"pts": [[0, sx, sy], [0.7, sx, sy], [1.2, sx - 40, sy], [1.5, sx - 40, sy], [2.3, sx - 100, sy], [2.6, sx - 100, sy]]},
        {"pts": [[1.3, k[0], k[1]], [2.7, k[0], k[1]]]}]}]
    steps += [tap("caret-end-3", *end)]
    # 2c: up a line with the second finger tapped (does the selection span lines?).
    steps += [{"op": "gesture", "name": "sel-tap-up", "settle": 1.0, "fingers": [
        {"pts": [[0, sx, sy], [0.7, sx, sy], [1.0, sx, sy], [1.6, sx, sy], [2.4, sx - 30, sy - 40], [2.6, sx - 30, sy - 40]]},
        {"pts": [[1.2, k[0], k[1]], [1.28, k[0], k[1]]]}]}]
elif kind == "keys":  # a long still hold, for a mid-gesture capture of what the keys show
    steps += [tap("caret-end", *end), drag("keys-hold", -30, 0, 3.0, hold=0.7)]
json.dump(steps, open(out, "w"), indent=0)
print(out, len(steps), "steps")
