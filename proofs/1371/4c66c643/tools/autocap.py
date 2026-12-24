"""Two-symbol keys and the automatic capital, docked iPad (#1354).
autocap.py <simulator> <tag> [apple]: each gesture in a freshly opened field, Dictus (or Apple's keyboard, AZERTY)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from sess import *
s = attach(sys.argv[1]); tag = sys.argv[2]; apple = len(sys.argv) > 3
C = f"{S}/re/caps/{tag}"; os.makedirs(C, exist_ok=True); bad = 0
s.install(f"{S}/re/bin/KbProbe.app")
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
def lang(l, k):
    sim("terminate", s.u, s.hostid); d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
    d("dictus.language", l); d("dictus.keyboardLayout", k); d("dictus.keyboardLayoutsByLanguage", "-dict", l, k)
    sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
def relaunch(text):
    sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid, "-text", text)
    end = time.time() + 8
    while time.time() < end:  # until the keyboard is up, then a moment for the capital
        q = s.ax()
        if any(i == "inputView" and f.get("height", 0) > 200 for i, _, f, _ in q) or any(l in ("Dicter", "Dictate") for _, l, _, _ in q): break
        time.sleep(.2)
    time.sleep(1)
def mode(): return next((q[1].split("mode=")[-1] for q in s.ax() if "mode=" in q[1]), "?")
def centre(f): return f["x"] + f["width"]/2, f["y"] + f["height"]/2
s.host()
LAY = {"azerty": ("fr", 11.4, 8.55, ",?.'"), "qwerty": ("en", 11.2, 8.5, ",!.?"), "qwertz": ("de", 12.5, 8.5, ",!.?")}
if apple:
    if "dictus" in mode():
        iv = s.find("inputView", 5); s.tap(iv["x"] + iv["width"]*.04, iv["y"] + iv["height"] - 40); time.sleep(2.5)
    LAY = {"azerty": LAY["azerty"]}
for k, (l, units, at, sym) in LAY.items():
    if not apple: lang(l, k); s.host()
    relaunch("Bonjour_tout"); m = mode(); print("==", k, m); assert ("dictus" in m) != apple, m
    if apple:
        ks = [q for q in s.ax() if q[2].get("width", 0) > 20 and q[2].get("y", 0) > 700]
        print([(q[1], q[0], *map(round, centre(q[2]))) for q in ks])
        f = lambda *n: centre(next(q[2] for q in ks if q[1] in n or q[0] in n))
        comma, period = f("virgule", ",", "?,", ", ?"), f("point", ".", "'.", ". '"); shift = f("maj", "Maj", "shift", "majuscule")
    else:
        iv = s.find("inputView", 5); W = iv["width"]; u = W/units; y = [r[0] for r in grid(s, f"{C}/{k}-letters.png")[:4]]
        comma, period, shift = (at*u, y[2]), ((at+1)*u, y[2]), (W*.04, y[2])
    print("comma", comma, "period", period, "shift", shift)
    def go(name, text, want, *acts, png=None):
        global bad
        relaunch(text); was = s.text() or ""
        for a in acts[:-1]: a(); time.sleep(.45)
        if png: s.shot(f"{C}/{k}-{png}.png")
        acts[-1](); time.sleep(.5); now = s.text() or ""; got = now[len(was):] if now.startswith(was) else now
        bad += got != want; print(f"{k} {name}: {got!r}, want {want!r} {'ok' if got == want else 'DIFFERENT'}", flush=True)
    t = lambda p: (lambda: s.tap(*p))
    fl = lambda p: (lambda: s.axe("drag", "--start-x", f"{p[0]:.1f}", "--start-y", f"{p[1]-8:.1f}", "--end-x", f"{p[0]:.1f}", "--end-y", f"{p[1]+18:.1f}", "--duration", ".25", "--steps", "20"))
    nop = lambda: None
    for where, text in (("empty field", ""), ("after « . »", "Bon._")):
        n = where.split()[0]
        go(f"{where}, tap comma key", text, sym[0], nop, t(comma), png=f"autocap-{n}")
        go(f"{where}, tap period key", text, sym[2], t(period))
        go(f"{where}, flick down comma key", text, sym[1], fl(comma))
        go(f"{where}, shift off, tap comma", text, sym[0], t(shift), t(comma))
        go(f"{where}, shift off then on, tap comma", text, sym[1], t(shift), nop, t(shift), t(comma), png=f"manual-{n}")
    go("mid-word, tap comma", "Bonjour", sym[0], t(comma))
    go("mid-word, shift, tap comma", "Bonjour", sym[1], t(shift), t(comma), png="manual-mid")
    go("mid-word, shift, tap period", "Bonjour", sym[3], t(shift), t(period))
print("BAD", bad)
