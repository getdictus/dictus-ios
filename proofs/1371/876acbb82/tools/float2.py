"""#1371 with #1370, iPad Air 11", Safari's address field. float.py <simulator> <tag> [digits]
Apple floating -> Dictus floating -> docked again, taps at each step, then crashes of the extension since the start."""
import os, sys, glob, datetime
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from sess import *
s = attach(sys.argv[1]); digits = "digits" in sys.argv; C = f"{S}/re/caps/{sys.argv[2]}"; os.makedirs(C, exist_ok=True); t0 = time.time()
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"; d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
d("dictus.language", "fr"); d("dictus.keyboardLayout", "azerty"); d("dictus.keyboardLayoutsByLanguage", "-dict", "fr", "azerty"); d("dictus.numberRowEnabled", "-bool", "YES" if digits else "NO")
sim("terminate", s.u, "study.kbprobe"); sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
def c(f): return f["x"] + f["width"]/2, f["y"] + f["height"]/2
def url(): return next((v for i, l, f, v in s.ax() if i in ("URL", "TabBarItemTitle", "UnifiedTabBarItemTitle") or l in ("Adresse", "Address") if v), "")
def up(): f = s.find("inputView", 3); return f
def state(n):
    s.shot(f"{C}/{n}.png"); f = up(); print(n, "dictus", f, "| field", repr(url()), flush=True); return f
def menu(x, y, want):
    s.batch(f"touch -x {x} -y {y} --down", "sleep 1.6", f"touch -x {x} -y {y} --up"); time.sleep(.6)
    m = next((q for q in s.ax() if q[1].startswith(want) and q[2].get("width", 0) > 0), None)
    if not m: print("no", want, "in", [q[1] for q in s.ax() if q[1]][-14:]); s.shot(f"{C}/menu-missing.png"); return False
    s.tap(*c(m[2])); time.sleep(3); return True
def taps(word):
    """Dictus floating: inputView spans the screen, so the keys are found from the system's globe under them."""
    g = s.apple()
    if not g: print("  no system globe"); return None
    gx, gy = c(g); was = url()
    for ch in word:
        r, i = next((r, row.index(ch)) for r, row in enumerate(["azertyuiop", "qsdfghjklm"]) if ch in row)
        s.tap(gx - 15.4 + 32*i, gy - 304 + 79*r); time.sleep(.25)
    time.sleep(.4); print("  tapped", repr(word), "field", repr(was), "->", repr(url()), "dictus", not s.isapple(), flush=True); return gx, gy
sim("terminate", s.u, "com.apple.mobilesafari"); sim("launch", s.u, "com.apple.mobilesafari"); time.sleep(3)
for _ in range(3):
    if up() or s.apple(): break
    d = next((q[2] for q in s.ax() if q[0] == "DoneButton"), None)
    if d: s.tap(*c(d)); time.sleep(1.5)
    f = next((q[2] for q in s.ax() if q[0] in ("URL", "TabBarItemTitle", "UnifiedTabBarItemTitle") or q[1] in ("Adresse", "Address")), None)
    s.tap(*(c(f) if f else (410, 54))); time.sleep(2.5)
s.shot(f"{C}/0-start.png"); f = up(); print("start", f, "system globe", s.apple(), "apple", s.isapple(), flush=True)
def dock(gx, gy): s.axe("drag", "--start-x", f"{gx+129:.0f}", "--start-y", f"{gy:.0f}", "--end-x", "410", "--end-y", "1176", "--duration", ".8", "--steps", "40"); time.sleep(2)
if f and f["y"] < 700 and s.apple(): dock(*c(s.apple())); f = up(); print("docked", f)
if f and not s.isapple(): print("to Apple", menu(f["width"]*.04, f["y"] + f["height"] - 36, "Fran"))
s.shot(f"{C}/0-apple-docked.png")
if "stop" in sys.argv: print([(q[0], q[1], q[2]) for q in s.ax() if q[0] or q[1]][:80]); sys.exit()
if not (up() or s.apple()): sys.exit("no keyboard")
for n in (1, 2):
    s.axe("gesture", "pinch", "-x", "410", "-y", "1000", "--radius", "300", "--scale", "0.15", "--duration", "1"); time.sleep(2)
    s.shot(f"{C}/{n}a-apple-floating.png"); g = s.apple(); print("globe", g)
    if not g: break
    menu(*c(g), "Dictus"); state(f"{n}b-dictus-floating"); at = taps("salut"); s.shot(f"{C}/{n}c-typed.png")
    if not at: break
    was = url(); s.tap(at[0]-15.4, at[1]-146); time.sleep(.6); s.tap(at[0]-15.4, at[1]-304); time.sleep(.6); print("  floating shift, a:", repr(was), "->", repr(url()), flush=True)
    if n == 2: s.tap(at[0]-15.4, at[1]-146); time.sleep(.4); s.shot(f"{C}/{n}c-shift-on.png"); print("  shift left on while docking")
    dock(*at)
    f = state(f"{n}d-docked-again")
    if f and f["y"] > 700:
        g = grid(s, f"{C}/{n}d-docked-again.png"); print("  rows", [(y, len(k)) for y, k in g], flush=True); was = url(); W = f["width"]
        for x, r in ((.5, 0), (2.5, 0), (8.55, 2)): s.tap(x*W/11.4, g[r][0]); time.sleep(.3)
        time.sleep(.3); print("  a, e and « , » ->", repr(was), "->", repr(url()), flush=True)
        u = W/11.4; y = g[2][0]
        was = url(); s.axe("drag", "--start-x", f"{8.55*u:.1f}", "--start-y", f"{y-8:.1f}", "--end-x", f"{8.55*u:.1f}", "--end-y", f"{y+18:.1f}", "--duration", ".25", "--steps", "20"); time.sleep(.5); print("  flick down « , »:", repr(was), "->", repr(url()), flush=True)
        was = url(); s.tap(.5*u, y); time.sleep(.7); s.shot(f"{C}/{n}e-docked-shift.png"); s.tap(.5*u, g[0][0]); time.sleep(.6); print("  shift, a:", repr(was), "->", repr(url()), flush=True)
        menu(W*.04, f["y"] + f["height"] - 36, "Fran")
cr = [p for p in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/DictusKeyboard*")) if os.path.getmtime(p) > t0]
log = sim("spawn", s.u, "log", "show", "--style", "compact", "--start", datetime.datetime.fromtimestamp(t0).strftime("%Y-%m-%d %H:%M:%S"), "--predicate", '(eventMessage CONTAINS "DictusKeyboard" OR process == "DictusKeyboard") AND (eventMessage CONTAINS "SIGABRT" OR eventMessage CONTAINS "Terminating app" OR eventMessage CONTAINS "negative")', t=120).stdout.splitlines()[1:]
print("crash reports", cr, "log lines", len(log), log[:3])
