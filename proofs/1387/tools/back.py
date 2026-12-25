"""How to get the plain letter back once the popup is open. back.py <sim> [tries]"""
from lib87 import *
s = get(sys.argv[1]); n = int(sys.argv[2]); x, y = s.keys["e"][:2]; out = open(f"{D}/back.jsonl", "a")
W = s.screen["width"]; my = y - 74  # the popup's lower row
def path(*pts):
    """Held 1.2 s, then through pts with a rest at each, one contact."""
    a = ["touch", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--down", "--input-mode", "selected"]
    r = s.axe(*a); tok = (r.stdout.split() or [""])[-1]; time.sleep(1.2); px, py = x, y
    for qx, qy in pts:
        for i in range(1, 9):
            s.axe("touch", "-x", f"{px+(qx-px)*i/8:.1f}", "-y", f"{py+(qy-py)*i/8:.1f}", "--down", "--input-mode", "selected", "--contact-token", tok)
        px, py = qx, qy; time.sleep(.4)
    u = s.axe("touch", "-x", f"{px:.1f}", "-y", f"{py:.1f}", "--up", "--input-mode", "selected", "--contact-token", tok); time.sleep(.6)
    return s.typed(), (r.stdout + r.stderr + u.stderr)[-160:] if "-v" in sys.argv else ""
one = {"10 pt aside on the key": (x+10, y+5), "down 30": (x, y+30), "down 64, next row": (x, y+64), "down 193, space bar row": (x, y+193),
       "side 65 on the row": (x+65, y), "side 260 on the row": (x+260, y), "right of the popup": (x+300, my), "left of the popup": (8, my), "far above": (x, my-300), "far corner": (W-20, my-300)}
for name, p in one.items():
    r = [s.hold("e", path=p)[0] for _ in range(n)]; print(name, r, flush=True); out.write(json.dumps([sys.argv[1], name, r], ensure_ascii=False)+"\n"); out.flush()
for name, pts in {"to « è », back on the key": [(x+30, my), (x, y)], "far right, back on the key": [(x+300, my), (x, y)], "down to the space bar, back on the key": [(x, y+193), (x, y)]}.items():
    r = []
    for _ in range(n): guard(); s.clean(); r.append(path(*pts))
    print(name, r, flush=True); out.write(json.dumps([sys.argv[1], name, [q[0] for q in r]], ensure_ascii=False)+"\n"); out.flush()
print("FIN")
