"""survey.py <sim> <tag> <letters> [upper] [tries]: hold each letter; try 1 with a capture."""
from lib87 import *
s = get(sys.argv[1]); tag = sys.argv[2]; up = "upper" in sys.argv; n = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 1
out = open(f"{D}/{tag}.jsonl", "a"); C = f"{D}/caps/{tag}"; os.makedirs(C, exist_ok=True)
for l in sys.argv[3].split(","):
    r = []; b = None
    for t in range(n):
        png = f"{C}/{l}.png" if t == 0 and not os.path.exists(f"{C}/{l}.png") else None
        got, bb = s.hold(l, png, upper=up); r.append(got); b = bb or b
    k = s.keys[l]; row = dict(key=l, x=k[0], y=k[1], w=k[2], upper=up, typed=r, blue=b, mode=s.mode, screen=s.screen["width"]); print(json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(row, ensure_ascii=False) + "\n"); out.flush()
