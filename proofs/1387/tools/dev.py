"""dev.py <sim> <devtype|-> <tag> <steps...>: es de (languages, portrait), up side (French a, e, o both ways), float."""
from lib87 import *
name, dev, tag = sys.argv[1:4]; steps = sys.argv[4:]
if dev == "-": guard(True); s = Pad(name, udid=open(f"{D}/{name}.udid").read().strip()); s.boot()
else: s = make(name, dev)
out = open(f"{D}/{tag}.jsonl", "a"); C = f"{D}/caps/{tag}"; os.makedirs(C, exist_ok=True)
def run(where, letters, n=1):
    s.read(); print(where, s.mode, s.screen, flush=True)
    for l in letters:
        if l not in s.keys: print("  no key", l, flush=True); continue
        r, b = [], None
        for t in range(n): got, bb = s.hold(l, f"{C}/{where}-{l}.png" if t == 0 else None); r.append(got); b = b or bb
        row = dict(where=where, key=l, at=s.keys[l], typed=r, blue=b, mode=s.mode); print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(row, ensure_ascii=False)+"\n"); out.flush()
for st in steps:
    if st in ("es", "de"): s.lang(st); s.read(); run(st, {"es": list("naeiouc") + ["s", "y", "ñ"], "de": list("usaoeicn") + ["y"]}[st])
    elif st == "fr": s.lang("fr"); s.read()
    elif st == "up": s.open(); s.read(); run("up", "eaoyn")
    elif st == "side":
        s.axe("rotate", "left"); time.sleep(3); s.open(); s.read(); run("side", "eaoyn"); s.axe("rotate", "right"); time.sleep(3)
    elif st == "float":
        s.open(); s.read(); k = s.keys; cy = k["g"][1]; W = s.screen["width"]
        s.axe("gesture", "pinch", "-x", f"{W/2:.0f}", "-y", f"{cy:.0f}", "--radius", "280", "--scale", "0.15", "--duration", "1"); time.sleep(2.5)
        s.shot(f"{C}/float-letters.png"); run("float", "eao")
print("FIN", time.strftime("%T"), flush=True)
