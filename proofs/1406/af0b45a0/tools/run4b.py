"""Dictus on one docked iPad, one way up: captures of every page, then typing.
run4b.py <name> <mini|11|13> <portrait|landscape> <tag> [caps|type|all]"""
import sys; from sess import *
name, size, orient, tag = sys.argv[1:5]; what = sys.argv[5] if len(sys.argv) > 5 else "all"
s = attach(name); C = f"{S}/caps/{name}/{tag}-{orient}"
import os
LAYOUT = os.environ.get("LAYOUT", "azerty")
def keymap(page="letters", field=False):
    iv = s.find("inputView", 5); W = iv["width"]
    j = json.loads(sh(f"{S}/../keys", size, str(W), LAYOUT, page, *(["f"] if field else [])).stdout)
    top = iv["y"] + iv["height"] - j["h"] ; K = {}
    # the system adds nothing under the grid inside inputView; checked against the captures
    for n, x, y, w, h in j["keys"]:
        n = n.replace("PadKey.Kind.", "")
        while n in K: n += "2"
        K[n] = (iv["x"] + x, top + y, w, h)
    K["_iv"] = iv; K["_h"] = j["h"]; return K
def t(K, *names):
    for n in names: s.tap(K[n][0], K[n][1]); time.sleep(.12)
    time.sleep(.5); return s.text()
def swipe(K, a, dx, dy, d=.25):
    x, y = K[a][:2]; s.axe("swipe", "--start-x", f"{x:.1f}", "--start-y", f"{y:.1f}", "--end-x", f"{x+dx:.1f}", "--end-y", f"{y+dy:.1f}", "--duration", str(d)); time.sleep(.7); return s.text()
def hold(K, a, d=1.0):
    x, y = K[a][:2]; s.batch(f"touch -x {x:.1f} -y {y:.1f} --down", f"sleep {d}", f"touch -x {x:.1f} -y {y:.1f} --up"); time.sleep(.6); return s.text()
def say(label, v): print(f"  {label}: {v!r}"[-190:], flush=True)
if what != "none": s.host()
else: s.host()
K = keymap(); print("==", tag, size, orient, "inputView", K["_iv"], "grid", K["_h"], flush=True)
s.shot(C + "-letters.png")
if what in ("caps", "all"):
    t(K, "shift"); s.shot(C + "-shift.png"); t(K, "shift")
    if "capsLock" in K: t(K, "capsLock"); s.shot(C + "-capslock.png"); t(K, "capsLock")
    t(K, "pageSwitch"); s.shot(C + "-123.png")
    N = keymap("numbers")
    if "symbolsSwitch" in N: t(N, "symbolsSwitch"); s.shot(C + "-symbols.png")
    t(K, "pageSwitch")
if what in ("type", "all"):
    say("de ", t(K, "d", "e", "space"))
    if "tab" in K:
        say("tab", t(K, "tab")); say("caps on: a z e r", t(K, "capsLock", "a", "z", "e", "r")); say("caps, space, q (stays on)", t(K, "space", "q"))
        say("caps, tab, w", t(K, "tab", "w"))
        t(K, "pageSwitch"); t(K, "pageSwitch"); say("caps after .?123 and back, s", t(K, "s"))
        s.shot(C + "-caps-return.png")
        say("caps on, q, caps off (second tap), q", t(K, "capsLock", "q", "capsLock", "q"))
