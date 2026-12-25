import sys; from sess import *
s = attach("k4b-iphone"); C = f"{S}/caps/{s.name}"
warm(s)
for tag, app in (("before", None), ("after", f"{S}/../app-k4b/DictusApp.app")):
    if app: s.install(app); warm(s)
    for o in ("portrait", "landscape"):
        if o == "landscape": turn(s, "left")
        print(tag, o, s.host()); iv = s.find("inputView", 5); print(iv); W, H, Y, X = iv["width"], iv["height"], iv["y"], iv["x"]
        s.shot(f"{C}/{tag}-{o}-letters.png")
        # rows, from the bottom of Dictus's own view: read once off the first capture
        g = [ (r[0], r[1]) for r in grid2(s, f"{C}/{tag}-{o}-letters.png", iv)]
        y4, y3 = g[3][0], g[2][0]; x0 = g[3][1] + 15
        s.tap(x0, y4); time.sleep(1); s.shot(f"{C}/{tag}-{o}-123.png"); s.tap(x0, y3); time.sleep(1); s.shot(f"{C}/{tag}-{o}-symbols.png")
        s.tap(x0, y4); time.sleep(1); s.tap(x0, y3); time.sleep(1); s.shot(f"{C}/{tag}-{o}-shift.png")
    turn(s, "right")
