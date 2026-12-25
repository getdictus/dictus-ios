"""dock.py <name>: boots, and docks again a keyboard the last run left floating (handle 129 pt right of the system globe)."""
import sys; from sess import *
s = attach(sys.argv[1]); s.boot()
for i in range(4):
    s.host(); time.sleep(2); f = s.find("inputView", 3)
    if f and f["width"] > 900 and f["height"] > 200: print("docked", f); break
    g = s.apple(); print("floating, globe", g, flush=True)
    if g:
        x, y = g["x"] + g["width"]/2, g["y"] + g["height"]/2
        s.axe("drag", "--start-x", f"{x+129:.0f}", "--start-y", f"{y:.0f}", "--end-x", "516", "--end-y", "1372", "--duration", ".8", "--steps", "40"); time.sleep(3)
else: s.shot(f"{S}/caps/dock-fail.png"); sys.exit("not docked")
sim("launch", s.u, "com.apple.mobilesafari"); time.sleep(8)
