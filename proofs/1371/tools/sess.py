from simlib import *
def attach(name):
    s = Sim(name, udid=open(f"{S}/{name}.udid").read().strip())
    s.group = sim("get_app_container", s.u, APP, "group.solutions.pivi.dictus").stdout.strip(); return s
import re
def grid(s, png, scale=2):
    """Rows of key centres and widths read off the screenshot."""
    s.shot(png); iv = s.find("inputView", 5)
    o = sh(f"{S}/work/bin/keyscan", png, str(scale), str(iv["y"] + 115), str(iv["y"] + iv["height"] - 4)).stdout
    rows = []
    for a, b in re.findall(r"(row \d+: y .*)\n   widths: (.*)", o):
        y0, y1 = map(float, re.search(r"y ([\d.]+)-([\d.]+)", a).groups()); rows.append([(y0 + y1)/2, float(re.search(r"first x ([\d.]+)", a).group(1)), [float(w) for w in b.split()]])
    for r, g in zip(rows, re.findall(r"gaps:\s*(.*)", o)):
        x, out = r[1], []; gs = [float(z) for z in g.split()] + [0]
        for w, gp in zip(r[2], gs): out.append((round(x + w/2, 1), w)); x += w + gp
        r.append(out)
    return [(r[0], r[3]) for r in rows]
def pages(s, tag, after):
    P = f"{S}/caps/{s.name}/{tag}"
    g = grid(s, P + "-letters.png"); print(tag); [print("  ", y, c) for y, c in g]
    sw = g[3][1][1]; s.tap(sw[0], g[3][0]); time.sleep(1); s.shot(P + "-123.png")
    s.tap(g[2][1][0][0], g[2][0]); time.sleep(1); s.shot(P + "-symbols.png")
    s.tap(sw[0], g[3][0]); time.sleep(1)
    s.tap(g[2][1][0][0], g[2][0]); time.sleep(.8); s.shot(P + "-shift.png"); s.tap(g[2][1][0][0], g[2][0]); time.sleep(.6)
    return g
def turn(s, d): print(s.axe("rotate", d).stderr[-200:]); time.sleep(3)
def grid2(s, png, iv):
    o = sh(f"{S}/work/bin/keyscan", png, "3", str(iv["y"] + 60), str(iv["y"] + iv["height"] - 2), str(iv["x"] + 2)).stdout; print(o[:900])
    return [((float(a) + float(b))/2, float(x)) for a, b, x in re.findall(r"y ([\d.]+)-([\d.]+) h .*first x ([\d.]+)", o)]
def warm(s, tries=10):
    """The first launches after a boot are slow: until the keyboard is up."""
    for i in range(tries):
        if s.host() and (s.find("inputView", 3) or {}).get("height", 0) > 200: print("warm after", i + 1, flush=True); return True
        s.shot(f"{S}/caps2/{s.name}-cold.png"); time.sleep(8)
    print("never warm", flush=True); return False
