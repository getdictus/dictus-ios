"""low.py <mini|13> <apple|app tag> <new|->: point 3 of the review. « e » held (French AZERTY) from places other than its middle, still or moved 8 pt, then lifted. Apple's keyboard, or a build of Dictus."""
import sys
size, tag, new = sys.argv[1:4]; way_ = sys.argv[4]; only_ = sys.argv[5:]; apple = tag == "apple"
CAP = {("mini", 0): (54.5, 55.5), ("mini", 1): (87.5, 75), ("13", 0): (64, 58), ("13", 1): (84.5, 75)}   # keycaps, PadKeyboardGeometry
CELL = {("mini", 0): (66.5, 64.5), ("mini", 1): (101.5, 86), ("13", 0): (71, 65), ("13", 1): (94.5, 84)}
if apple:
    sys.path.insert(0, "~/Library/Caches/k1387/m87"); from lib87 import *
    H = "~/Library/Caches/k1387/code"; uf = f"{H}/k1387-{size}.udid"; T0 = time.time()
    DEV = {"mini": "iPad-mini-A17-Pro", "13": "iPad-Pro-13-inch-M5-12GB"}
    guard(new == "new")
    if new == "new": s = Pad(f"k1387-{size}", DEV[size], runtime="iOS-26-5"); open(uf, "w").write(s.u)
    else: s = Pad(f"k1387-{size}", udid=open(uf).read().strip())
    s.boot()
    sh("simslim", "on", s.u, "--keep", "com.apple.remindd", t=300); s.install(f"{B}/work/bin/KbProbe.app"); s.lang("fr"); s.read()
else:
    sys.argv = ["shots.py", size, tag, new, "none"]
    src = open("~/Library/Caches/k1387/code/shots.py").read().split("for part in (only")[0]; exec(src)
    language("fr")
def bg(*a): return subprocess.Popen(["axe", *a, "--udid", s.u], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
s.bg = bg
def sent(p):
    """A touch the tool did not send stops the run: its empty result would look like the keyboard's."""
    e = p.communicate()[1]
    if p.returncode: sys.exit(f"TOOL {p.returncode} {e.strip()[:300]}")
C = f"{H}/caps-low"; os.makedirs(C, exist_ok=True); out = open(f"{H}/low.jsonl" if apple else f"{H}/lownew.jsonl", "a")
def cases(turned):
    (cw, ch), (w, h) = CAP[size, turned], CELL[size, turned]
    return [("still, middle", 0, 0, 0, 0), ("still, bottom of the keycap", 0, ch/2-2, 0, 0), ("still, in the gap under it", 0, h/2-1.5, 0, 0),
            ("8 pt down across the keycap's bottom", 0, ch/2-4, 0, 8), ("middle to the same place", 0, 0, 0, ch/2+4),
            ("still, right edge of the keycap", cw/2-2, 0, 0, 0), ("still, in the gap beside it", w/2-1.5, 0, 0, 0),
            ("8 pt right, out of the keycap", cw/2-3, 0, 8, 0), ("8 pt right, into the next key", w/2-4, 0, 8, 0), ("middle to the next key's edge", 0, 0, w/2+4, 0),
            ("8 pt up from the keycap's top", 0, -ch/2+3, 0, -8), ("8 pt down, on the keycap", 0, -4, 0, 8)] + [(f"middle to {d} pt down", 0, 0, 0, d) for d in ((30, 34, 38) if turned else (25, 28, 33) if size == "mini" else (30, 33, 36))]
def series(turned):
    way = "landscape" if turned else "portrait"; X, Y, W, HH = s.keys["e"][:4]; print("==", size, tag, way, s.mode, "e", (X, Y, W, HH), "text", s.text(), flush=True); s.shot(f"{C}/{size}-{tag}-{way}-keyboard.png")
    for n, (name, dx, dy, mx, my) in enumerate(cases(turned)):
        if only_ and not any(q in name for q in only_): continue
        got = []; blue = None
        for k in range(3):
            guard(); s.clean(); x, y = X+dx, Y+dy; png = f"{C}/{size}-{tag}-{way}-{n:02d}.png" if k == 0 else None; long = 2.4 if png else 1.5
            if mx or my: p = s.bg("drag", "--start-x", f"{x:.2f}", "--start-y", f"{y:.2f}", "--end-x", f"{x+mx:.2f}", "--end-y", f"{y+my:.2f}", "--hold", f"{long}", "--duration", ".4", "--steps", "16")
            else: p = s.bg("touch", "-x", f"{x:.2f}", "-y", f"{y:.2f}", "--down", "--up", "--delay", f"{long}")
            if png: time.sleep(1.5); s.shot(png); blue = highlight(png, s.screen)
            sent(p); time.sleep(.7); got.append(s.typed())
        row = dict(size=size, keyboard=tag, way=way, case=name, start=[round(dx, 2), round(dy, 2)], move=[mx, my], typed=got, selected_during_hold=blue, key=[X, Y, W, HH], mode=s.mode)
        print("  ", json.dumps(row, ensure_ascii=False), f"{time.time()-T0:.0f}s", flush=True); out.write(json.dumps(row, ensure_ascii=False)+"\n"); out.flush()
if way_ == "portrait": series(0)
else:
    s.axe("rotate", "left"); time.sleep(3)
    if apple: s.open(); s.read()
    else: language("fr")
    series(1); s.axe("rotate", "right"); time.sleep(2)
print("LOW-DONE", size, tag, way_, f"{time.time()-T0:.0f}s", flush=True)
