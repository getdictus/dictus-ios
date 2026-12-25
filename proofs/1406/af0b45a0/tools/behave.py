"""Typing on the docked iPad, one way up: number row, flick, sideways slide, held « · », return,
autocorrect, swiped words, « . » in a URL field. behave.py <name> <mini|11|13> <portrait|landscape> <tag>"""
import sys; sys.argv = sys.argv[:5] + ["none"]
from run4b import *
u = K["a"][2]
if size == "13":
    say("é by tap", t(K, "é")); say("shift é -> 2", t(K, "shift", "é"))
    say("flick é -> 2", swipe(K, "é", 0, 26)); say("slide é sideways -> \"", swipe(K, "é", u, 0))
    say("letters after", t(K, "space"))
p = "," if "," in K else ";"
say(f"tap {p}", t(K, p)); say(f"flick down {p}", swipe(K, p, 0, 26)); say(f"slide right from {p}", swipe(K, p, u, 0)); say(f"slide left from {p}", swipe(K, p, -u, 0))
t(K, "space", "pageSwitch"); N = keymap("numbers"); say("hold - ->", hold(N, "-")); t(K, "pageSwitch")
say("return", t(K, "returnKey"))
for c in "bonjo": s.tap(K[c][0], K[c][1]); time.sleep(.1)
s.tap(K["i"][0] - u*.42, K["i"][1]); time.sleep(.1); s.tap(*K["r"][:2]); time.sleep(.4); say("bonjo(i/u)r + space", t(K, "space"))
for word in ("bonjour", "maison", "demain"):
    w = [K[c][:2] for c in word]; pts = []
    for (ax, ay), (bx, by) in zip(w, w[1:]):
        n = max(2, int(((bx-ax)**2 + (by-ay)**2)**.5/56)); pts += [(ax + (bx-ax)*i/n, ay + (by-ay)*i/n) for i in range(n)]
    pts.append(w[-1]); r = sh("axe", "draw", "--udid", s.u, "--duration", "0.9", "--", *[f"{x:.1f},{y:.1f}" for x, y in pts]); time.sleep(1); say("swipe " + word, s.text() if not r.returncode else r.stderr[-150:])
s.shot(C + "-typed.png")
