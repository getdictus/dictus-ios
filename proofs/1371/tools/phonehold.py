"""iPhone 17: hold « - », tap it, hold « · »'s own key, on one build. python3 phonehold.py <tag>"""
import sys, subprocess; from sess import *
s = attach("k4a-iphone"); T = sys.argv[1]; C = f"{S}/caps2/dot"; os.makedirs(C, exist_ok=True)
def hold(x, y, png):
    p = subprocess.Popen(["axe", "batch", "--step", f"touch -x {x:.1f} -y {y:.1f} --down", "--step", "sleep 2.5", "--step", f"touch -x {x:.1f} -y {y:.1f} --up", "--udid", s.u], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.8); s.shot(png); p.wait()
def ready():
    sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(3); return s.find("inputView", 8)
iv = ready(); W = iv["width"]; s.shot(f"{C}/iphone-{T}-letters.png")
g = [621.0, 666.8, 720.8, 774.8]; u = W/10   # rows and keys measured on this iPhone the same day
def go(name, act, symbols=False, png=None):
    ready(); s.tap(28, g[3]); time.sleep(.8)
    if symbols: s.tap(28, g[2]); time.sleep(.8)
    if png: s.shot(png)
    was = s.text() or ""; act(); time.sleep(.6); print("RESULT", name, repr((s.text() or "")[len(was):]), flush=True)
go("tap -", lambda: s.tap(.5*u, g[1]), png=f"{C}/iphone-{T}-123.png")
go("hold -", lambda: hold(.5*u, g[1], f"{C}/iphone-{T}-hold.png"))
go("tap ·", lambda: s.tap(9.5*u, g[1]), True, f"{C}/iphone-{T}-symbols.png")
go("hold ·", lambda: hold(9.5*u, g[1], f"{C}/iphone-{T}-holddot.png"), True)
