from lib87 import *
guard(); s = Pad("k1387-mini", udid=open(f"{D}/k1387-mini.udid").read().strip()); s.boot(); s.open(); s.read()
out = open(f"{D}/fr-mini.jsonl", "a"); C = f"{D}/caps/fr-mini"
done = {}
def run(l, n, cap, upper=False):
    r, b = [], None; f = f"{C}/{'up-' if upper else ''}{l if l != '´' else 'apos'}.png"
    for t in range(n):
        got, bb = s.hold(l, f if cap and t == 0 else None, upper=upper); r.append(got); b = b or bb
    row = dict(key=l, x=s.keys[l][0], upper=upper, typed=r, blue=b); out.write(json.dumps(row, ensure_ascii=False) + "\n"); out.flush(); print(row, flush=True); return b
menus = ["a", "e", "u", "i", "o"]
a = next(k for k, v in s.keys.items() if abs(v[0]-495.75) < 5 and abs(v[1]-1016.25) < 5); print("apostrophe key:", repr(a), flush=True); menus += ["c", "n"]
s.keys["´"] = s.keys[a]
for l in "´ , .".split():
    if run(l, 1, True): menus.append(l)
print("menus", menus, flush=True)
for l in menus: run(l, 2, False)
for l in ("e", "a"): run(l, 3, True, True)
print("FIN", time.strftime("%T"), flush=True)
