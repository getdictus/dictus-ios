"""#1371 with #1370, iPad Air 11", Safari's address field. float.py <simulator> <tag> [digits]
Apple floating -> Dictus floating -> docked again, taps at each step, then crashes of the extension since the start."""
import os, sys, glob, datetime
from sess import *
s = attach(sys.argv[1]); digits = "digits" in sys.argv; C = f"{S}/caps/float13-{sys.argv[2]}"; os.makedirs(C, exist_ok=True); t0 = time.time()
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
def taps(word, g):
    """Dictus floating: inputView spans the screen, so the keys are found from the system's globe under them."""
    gx, gy = c(g); was = url()
    for ch in word:
        r, i = next((r, row.index(ch)) for r, row in enumerate(["azertyuiop", "qsdfghjklm"]) if ch in row)
        s.tap(gx - 15.4 + 32*i, gy - 366 + 96*r); time.sleep(.25)
    time.sleep(.4); print("  tapped", repr(word), "field", repr(was), "->", repr(url()), "dictus", not s.isapple(), flush=True); return gx, gy
sim("terminate", s.u, "com.apple.mobilesafari"); sim("launch", s.u, "com.apple.mobilesafari"); time.sleep(3)
for _ in range(3):
    if up() or s.apple(): break
    d = next((q[2] for q in s.ax() if q[0] == "DoneButton"), None)
    if d: s.tap(*c(d)); time.sleep(1.5)
    f = next((q[2] for q in s.ax() if q[0] in ("URL", "TabBarItemTitle", "UnifiedTabBarItemTitle") or q[1] in ("Adresse", "Address")), None)
    s.tap(*(c(f) if f else (516, 54))); time.sleep(2.5)
s.shot(f"{C}/0-start.png"); f = up(); print("start", f, "system globe", s.apple(), "apple", s.isapple(), flush=True)
def tip():
    q = next((q[2] for q in s.ax() if q[1] == "Continuer" and q[2].get("width", 0) > 0), None)
    if q: s.tap(*c(q)); time.sleep(1.5); print('  Apple tip closed')
def drop(gx, gy): s.axe("drag", "--start-x", f"{gx+129:.0f}", "--start-y", f"{gy:.0f}", "--end-x", "516", "--end-y", "1372", "--duration", ".8", "--steps", "40"); time.sleep(2.5)
def dock(gx, gy):
    """Dictus floating -> Apple's floating -> Apple's docked -> Dictus docked: on iPadOS 27.2 a dropped third-party keyboard does not dock."""
    print("  to Apple floating", menu(gx, gy, "Fran")); tip(); g = s.apple(); drop(*(c(g) if g else (gx, gy))); f = up(); print("  Apple docked", f, flush=True)
    if f: print("  to Dictus docked", menu(f["width"]*.04, f["y"] + f["height"] - 36, "Dictus"))
if f and f["y"] < 700 and s.apple(): dock(*c(s.apple())); f = up(); print("docked", f)
if f and not s.isapple(): print("to Apple", menu(f["width"]*.04, f["y"] + f["height"] - 36, "Fran"))
s.shot(f"{C}/0-apple-docked.png")
if "stop" in sys.argv: print([(q[0], q[1], q[2]) for q in s.ax() if q[0] or q[1]][:80]); sys.exit()
if not (up() or s.apple()): sys.exit("no keyboard")
for n in (1, 2):
    s.axe("gesture", "pinch", "-x", "516", "-y", "1180", "--radius", "380", "--scale", "0.15", "--duration", "1"); time.sleep(2)
    s.shot(f"{C}/{n}a-apple-floating.png"); g = s.apple(); print("globe", g)
    if not g: break
    menu(*c(g), "Dictus"); state(f"{n}b-dictus-floating"); at = taps("salut", g); s.shot(f"{C}/{n}c-typed.png")
    if not at: break
    dock(*at)
    tip(); f = state(f"{n}d-docked-again")
    if f and f["y"] > 700:
        g = grid(s, f"{C}/{n}d-docked-again.png"); print("  rows", [(y, len(k)) for y, k in g], flush=True); was = url(); W = f["width"]
        for x, r in ((2.5, 0), (2.04, 1), (4.04, 1), (8.77, 3)): s.tap(x*W/14.54, g[r][0]); time.sleep(.3)
        time.sleep(.3); print("  é, a, e and « , » ->", repr(was), "->", repr(url()), flush=True)
        menu(W*.04, f["y"] + f["height"] - 36, "Fran")
cr = [p for p in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/DictusKeyboard*")) if os.path.getmtime(p) > t0]
log = sim("spawn", s.u, "log", "show", "--style", "compact", "--start", datetime.datetime.fromtimestamp(t0).strftime("%Y-%m-%d %H:%M:%S"), "--predicate", '(eventMessage CONTAINS "DictusKeyboard" OR process == "DictusKeyboard") AND (eventMessage CONTAINS "SIGABRT" OR eventMessage CONTAINS "Terminating app" OR eventMessage CONTAINS "negative")', t=120).stdout.splitlines()[1:]
print("crash reports", cr, "log lines", len(log), log[:3])
