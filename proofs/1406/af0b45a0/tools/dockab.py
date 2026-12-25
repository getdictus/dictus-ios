"""dockab.py <name> <tag>: Safari. Floats a keyboard, drags its handle onto the bottom edge, then says what is on screen 2, 5 s
later, and after leaving the field and coming back. First Apple's keyboard, then Dictus's."""
import sys; from sess import *
s = attach(sys.argv[1]); C = f"{S}/caps/dockab-{sys.argv[2]}"
c = lambda f: (f["x"] + f["width"]/2, f["y"] + f["height"]/2)
def st(n):
    f = s.find("inputView", 1.5); g = s.apple(); s.shot(f"{C}/{n}.png")
    print(f"  {n}: inputView", f and (f["x"], f["y"], f["width"], f["height"]), "globe", g and tuple(round(v) for v in c(g)), "apple", s.isapple(), flush=True); return f, g
def menu(x, y, want):
    s.batch(f"touch -x {x} -y {y} --down", "sleep 1.6", f"touch -x {x} -y {y} --up"); time.sleep(.6)
    m = next((q for q in s.ax() if q[1].startswith(want) and q[2].get("width", 0) > 0), None)
    if m: s.tap(*c(m[2])); time.sleep(2.5)
    print("  menu", want, bool(m), flush=True)
def field():
    f = next((q[2] for q in s.ax() if q[0] in ("URL", "TabBarItemTitle", "UnifiedTabBarItemTitle") or q[1] in ("Adresse", "Address")), None)
    s.tap(*(c(f) if f else (516, 54))); time.sleep(2.5)
def dock(g):
    x, y = c(g); s.axe("drag", "--start-x", f"{x+129:.0f}", "--start-y", f"{y:.0f}", "--end-x", "516", "--end-y", "1372", "--duration", ".8", "--steps", "40"); time.sleep(2)
def floated(): s.axe("gesture", "pinch", "-x", "516", "-y", "1180", "--radius", "380", "--scale", "0.15", "--duration", "1"); time.sleep(2)
sim("terminate", s.u, "com.apple.mobilesafari"); sim("launch", s.u, "com.apple.mobilesafari"); time.sleep(4); field()
f, g = st("0-start")
if f: menu(f["width"]*.04, f["y"] + f["height"] - 36, "Fran")
floated(); f, g = st("1-apple-floating")
if g: dock(g); st("2-apple-dropped")
floated(); f, g = st("3-apple-floating-again")
if g:
    menu(*c(g), "Dictus"); f, g2 = st("4-dictus-floating"); dock(g2 or g); st("5-dictus-dropped-2s"); time.sleep(3); st("6-dictus-dropped-5s")
    s.tap(516, 700); time.sleep(1.5); field(); st("7-dictus-refocused")
