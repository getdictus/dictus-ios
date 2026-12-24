import sys; from sess import *
s = attach(sys.argv[1]); s.host()
AZ = [list("azertyuiop") + ["del"], list("qsdfghjklm") + ["ret"], ["sh"] + list("wxcvbn") + ["acc", ",", ".", "sh2"], ["globe", "123", "emoji", " ", "123b", "hide"]]
def layout():
    # cells from units: the drawn keys are checked in the captures
    g = grid(s, f"{S}/caps/{s.name}/use.png"); iv = s.find("inputView"); W = iv["width"]
    K = {}
    ys = [r[0] for r in g[:4]]; u = W / 11.4
    def put(row, names, x, ws):
        for n, w in zip(names, ws): K[n] = (x + w*u/2, ys[row]); x += w*u
    put(0, AZ[0], 0, [1]*10 + [1.4]); put(1, AZ[1], .2*u, [1]*10 + [1.2]); put(2, AZ[2], 0, [1.05] + [1]*9 + [1.35])
    pts = {"globe": 0.045, "123": .137, "emoji": .228, " ": .5, "123b": .76, "hide": .93}
    for n, f in pts.items(): K[n] = (W*f, ys[3])
    return K, u
def typ(K, seq):
    for a in seq: s.tap(*K[a]) ; time.sleep(.12)
    time.sleep(.6); return s.text()
def clear():
    s.host()
def run(tag):
    K, u = layout(); print("==", tag, "u", round(u, 1))
    base = s.text(); print("typed 'de ':", repr(typ(K, ["d", "e", " "])))
    print("two-symbol taps ', .':", repr(typ(K, [",", "."])))
    x, y = K[","]; s.axe("swipe", "--start-x", str(x), "--start-y", str(y - 8), "--end-x", str(x), "--end-y", str(y + 16), "--duration", ".2"); time.sleep(.6); print("flick ',' ->", repr(s.text()))
    x, y = K["."]; s.axe("swipe", "--start-x", str(x), "--start-y", str(y - 8), "--end-x", str(x), "--end-y", str(y + 16), "--duration", ".2"); time.sleep(.6); print("flick '.' ->", repr(s.text()))
    print("right shift + a:", repr(typ(K, [" ", "sh2", "a"])))
    print("left shift + ',':", repr(typ(K, ["sh", ","])))
    print("delete x2:", repr(typ(K, ["del", "del"])))
    s.tap(*K["123b"]); time.sleep(.8); s.shot(f"{S}/caps/{s.name}/{tag}-123b.png"); s.tap(*K["a"]); time.sleep(.2); s.tap(*K["q"]); time.sleep(.2); s.tap(*K["w"]); time.sleep(.2); print("right .?123, 1 @ %:", repr(s.text())); s.tap(*K["123b"]); time.sleep(.6)
    print("return:", repr(typ(K, ["ret"])))
    # autocorrect: bonjoir, the slip tapped near the u/i border
    for c in "bonjo": s.tap(*K[c]); time.sleep(.12)
    s.tap(K["i"][0] - u*.42, K["i"][1]); time.sleep(.12); s.tap(*K["r"]); time.sleep(.5); s.shot(f"{S}/caps/{s.name}/{tag}-bonjoir.png")
    print("bonjoir + space:", repr(typ(K, [" "])))
    xs = []
    for c in "port":
        x, y = K[c]; s.tap(x, y + (22 if c == "p" else 0)); time.sleep(.12)
    print("low p, port:", repr(typ(K, [" "])))
    for word in ("bonjour", "maison", "demain"):
        pts = []
        w = [K[c] for c in word]
        for (ax, ay), (bx, by) in zip(w, w[1:]):
            n = max(2, int(((bx-ax)**2 + (by-ay)**2)**.5/14)); pts += [(ax + (bx-ax)*i/n, ay + (by-ay)*i/n) for i in range(n)]
        pts.append(w[-1])
        r = sh("axe", "draw", "--udid", s.u, *DRAW(pts)); time.sleep(1.2); print("swipe", word, "->", repr(s.text()), r.stderr[:200])
    s.shot(f"{S}/caps/{s.name}/{tag}-swipes.png")
def DRAW(p): return ["--duration", "0.9", "--"] + [f"{x:.1f},{y:.1f}" for i, (x, y) in enumerate(p) if i % 4 == 0 or i == len(p)-1]
if __name__ == "__main__":
    run("use-portrait"); turn(s, "left"); s.host(); run("use-landscape"); turn(s, "right")
    print(*s.log("spatial", 6), sep="\n")
