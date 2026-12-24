"""« · » held on « - », docked iPad (#1354): python3 hold.py <simulator>. Then Apple's own popup."""
import sys, subprocess; from sess import *
s = attach(sys.argv[1]); C = f"{S}/caps2/dot"; os.makedirs(C, exist_ok=True)
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
def lang(l, k):
    sim("terminate", s.u, s.hostid); d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
    d("dictus.language", l); d("dictus.keyboardLayout", k); d("dictus.keyboardLayoutsByLanguage", "-dict", l, k)
    sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
def hold(x, y, png=None):
    p = subprocess.Popen(["axe", "batch", "--step", f"touch -x {x:.1f} -y {y:.1f} --down", "--step", "sleep 2.5", "--step", f"touch -x {x:.1f} -y {y:.1f} --up", "--udid", s.u], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    time.sleep(1.8)
    if png: s.shot(png)
    e = p.communicate()[1]
    if p.returncode: print("batch", e[-200:])
KEYS = {"azerty": ("fr", 8.7, 1, 11.4), "qwerty": ("en", 2.5, 2, 11.2), "qwertz": ("de", 10.5, 2, 12.5)}
bad = 0
for k, (l, at, row, units) in KEYS.items():
    lang(l, k); print("==", k, "host", s.host())
    iv = s.find("inputView", 5); W = iv["width"]; u = W/units
    y = [r[0] for r in grid(s, f"{C}/{k}-letters.png")[:4]]
    def go(name, want, act, png=None):
        global bad
        s.host(); s.tap(W*.137, y[3]); time.sleep(.8)
        if png: s.shot(png)
        was = s.text() or ""; act(); time.sleep(.6); now = s.text() or ""; got = now[len(was):] if now.startswith(was) else now
        bad += got != want; print(f"{k} {name}: {got!r}, want {want!r} {'ok' if got == want else 'DIFFERENT'}", flush=True)
    x, yy = at*u, y[row]; print(f"« - » at ({x:.0f},{yy:.0f}), held 2.5 s")
    go("tap -", "-", lambda: s.tap(x, yy), f"{C}/{k}-123.png")
    go("hold -", "\u00b7", lambda: hold(x, yy, f"{C}/{k}-hold.png"))
    go("down 24 on -", "-", lambda: s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{yy-8:.1f}", "--end-x", f"{x:.1f}", "--end-y", f"{yy+16:.1f}", "--duration", ".25", "--steps", "20"))
    go("hold - then lift 1.6 keys below", "-", lambda: s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{yy:.1f}", "--end-x", f"{x:.1f}", "--end-y", f"{yy+u*1.6:.1f}", "--hold", "1.2", "--duration", ".3", "--steps", "15"))
    if k == "azerty":
        px, py = 9.55*u, y[2]
        go("tap .", ".", lambda: s.tap(px, py))
        go("flick .", "'", lambda: s.axe("drag", "--start-x", f"{px:.1f}", "--start-y", f"{py-8:.1f}", "--end-x", f"{px:.1f}", "--end-y", f"{py+16:.1f}", "--duration", ".25", "--steps", "20"))
        go("hold .", ".", lambda: hold(px, py))
        s.host(); was = s.text(); hold(2.5*u, y[0], f"{C}/azerty-e-hold.png"); time.sleep(.6); print("info, letters page, hold e:", repr((s.text() or "")[len(was):]))
print("BAD", bad)
# Apple's keyboard, AZERTY: what its « - » offers, for the record.
try:
    lang("fr", "azerty"); s.host(); s.tap(W*.045, y[3]); time.sleep(2.5); print("apple", s.isapple())
    n = next((q[2] for q in s.ax() if q[1] in ("nombres", "numbers") and q[2].get("width", 0) > 0), None)
    if n: s.tap(n["x"]+n["width"]/2, n["y"]+n["height"]/2); time.sleep(1.2)
    print([(q[1], q[2].get("x"), q[2].get("y")) for q in s.ax() if q[1]][-60:])
    f = next((q[2] for q in s.ax() if q[1].lower() in ("-", "tiret", "trait d’union", "trait d'union", "hyphen", "dash")), None)
    if f: hold(f["x"]+f["width"]/2, f["y"]+f["height"]/2, f"{C}/apple-azerty-hold.png"); print("apple hold typed", repr(s.text()))
except Exception as e: print("apple part failed", e)
