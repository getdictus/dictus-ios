from lib87 import *
guard(True); s = Pad("k1387-13", udid=open(f"{D}/k1387-13.udid").read().strip()); s.boot(); s.open(); s.read(); C = f"{D}/caps/p13"; out = open(f"{D}/p13.jsonl", "a")
s.hold("e")
for l, cap, n in (("o", 1, 3), ("e", 0, 2), ("a", 0, 2), ("u", 1, 1), ("i", 1, 1), ("c", 1, 1)):
    r, b = [], None
    for t in range(n): got, bb = s.hold(l, f"{C}/up2-{l}.png" if cap and t == 0 else None); r.append(got); b = b or bb
    print(l, r, b, flush=True); out.write(json.dumps(dict(where="up again", key=l, typed=r, blue=b), ensure_ascii=False)+"\n"); out.flush()
print("FIN")
