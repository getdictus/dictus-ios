"""iPhone 17 upright: four pages. phone.py <tag> <app>"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from sess import *
s = attach("k1371-iphone"); C = f"{S}/re/caps/iphone"; os.makedirs(C, exist_ok=True); tag = sys.argv[1]
s.install(sys.argv[2]); print("warm", warm(s)); s.host(); time.sleep(1); iv = s.find("inputView", 5); print(iv)
s.shot(f"{C}/{tag}-letters.png"); W, B = iv["width"], iv["y"] + iv["height"]
g = grid2(s, f"{C}/{tag}-letters.png", iv); y3, y4 = g[2][0], g[3][0]; x = g[3][1] + 15
for name, yy in (("123", y4), ("symbols", y3)): s.tap(x, yy); time.sleep(1); s.shot(f"{C}/{tag}-{name}.png")
s.tap(x, y4); time.sleep(1); s.tap(x, y3); time.sleep(1); s.shot(f"{C}/{tag}-shift.png")
