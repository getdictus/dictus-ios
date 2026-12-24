"""Docked both ways up on the fixed head: rows, a flick on a two-symbol key, « · » held on « - »."""
import os, sys, subprocess
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from sess import *
while sh('pgrep', '-f', 'swift-test|xcodebuild|autocap.py k1371').stdout.strip(): time.sleep(2)
s = attach(sys.argv[1]); C = f"{S}/re/caps/{sys.argv[2]}"; bad = 0
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"; d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
d("dictus.language", "fr"); d("dictus.keyboardLayout", "azerty"); d("dictus.keyboardLayoutsByLanguage", "-dict", "fr", "azerty"); sim("spawn", s.u, "pkill", "-f", "DictusKeyboard")
for o in ("portrait", "landscape"):
    if o == "landscape": turn(s, "left")
    print("==", o, s.host()); iv = s.find("inputView", 5); W, u = iv["width"], iv["width"]/11.4; print(iv)
    g = grid(s, f"{C}/docked-{o}-letters.png"); y = [r[0] for r in g[-4:]]; print("rows", [(r[0], len(r[1])) for r in g])
    def go(name, want, act):
        global bad
        was = s.text() or ""; act(); time.sleep(.5); now = s.text() or ""; got = now[len(was):] if now.startswith(was) else now
        bad += got != want; print(f"{name}: {got!r}, want {want!r} {'ok' if got == want else 'DIFFERENT'}", flush=True)
    fl = lambda x: s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{y[2]-8:.1f}", "--end-x", f"{x:.1f}", "--end-y", f"{y[2]+18:.1f}", "--duration", ".25", "--steps", "20")
    go("tap ,", ",", lambda: s.tap(8.55*u, y[2])); go("flick down ,", "?", lambda: fl(8.55*u)); go("flick down .", "'", lambda: fl(9.55*u))
    s.tap(W*.137, y[3]); time.sleep(.7); s.shot(f"{C}/docked-{o}-123.png"); x, yy = 8.7*u, y[1]
    go("tap -", "-", lambda: s.tap(x, yy))
    p = subprocess.Popen(["axe", "touch", "-x", f"{x:.1f}", "-y", f"{yy:.1f}", "--down", "--up", "--delay", "2", "--udid", s.u], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    was = s.text() or ""; time.sleep(1); s.shot(f"{C}/docked-{o}-hold.png"); p.wait(); time.sleep(.5); got = (s.text() or "")[len(was):]; bad += got != "\u00b7"; print("hold -:", repr(got))
turn(s, "right"); print("BAD", bad)
