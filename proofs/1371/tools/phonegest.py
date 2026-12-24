"""iPhone 17, 123 page and letters: the same taps and slides on two builds. Prints the text only."""
import sys; from sess import *
s = attach("k4a-iphone")
def ready():
    sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(3); return s.find("inputView", 8)
iv = ready(); W = iv["width"]
png = f"{S}/caps2/k4a-iphone/gest.png"; s.shot(png); g = [r[0] for r in grid2(s, png, iv)][:4]; print("rows", g)
u = W/10; per, com = W*.31, W*.435   # « . » and « , » of row 3 on the 123 page
def go(name, x, y, dx=0, dy=0, page=True):
    ready()
    if page: s.tap(28, g[3]); time.sleep(.8)
    was = s.text() or ""
    if dx or dy: s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{y:.1f}", "--end-x", f"{x+dx:.1f}", "--end-y", f"{y+dy:.1f}", "--duration", ".25", "--steps", "20")
    else: s.tap(x, y)
    time.sleep(.6); print("RESULT", name, repr((s.text() or "")[len(was):]), flush=True)
go("tap .", per, g[2]); go("tap ,", com, g[2])
go("sideways . to ,", per, g[2], com-per); go("sideways , to .", com, g[2], per-com)
go("diagonal . to ,", per, g[2]-10, com-per, 20); go("down 24 .", per, g[2]-8, 0, 24)
go("5 to 4", 4.5*u, g[0], -u); go("letter tap e", 2.5*u, g[0], page=False)
