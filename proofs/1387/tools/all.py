"""#1387, second round. all.py <sim> <devtype|-> <tag> <steps...>
One capture and three lifts per letter: one axe batch, one read of the text. Steps already finished (in <tag>.done) are skipped."""
from lib87 import *
T0 = time.time(); LIMIT = 17.5*60
name, dev, tag = sys.argv[1:4]; steps = sys.argv[4:]; big = tag == "13"
KBD.update(en="en_US@sw=QWERTY;hw=Automatic", deq=f"de_DE@sw={'QWERTY-ISO' if big else 'QWERTY'};hw=Automatic", deqp="de_DE@sw=QWERTY;hw=Automatic", esqp="es_ES@sw=QWERTY;hw=Automatic", esq=f"es_ES@sw={'QWERTY-ISO' if big else 'QWERTY'};hw=Automatic")
C = f"{D}/caps/r2-{tag}"; os.makedirs(C, exist_ok=True); out = open(f"{D}/r2-{tag}.jsonl", "a"); donef = f"{D}/r2-{tag}.done"
done = set(open(donef).read().split()) if os.path.exists(donef) else set()
s = make(name, dev) if dev != "-" else Pad(name, udid=open(f"{D}/{name}.udid").read().strip())
if dev == "-": guard(True); s.boot()
base = [None]
def fresh():
    sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(3.5); s.read(); base[0] = s.text() or ""
def put(row): print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(row, ensure_ascii=False)+"\n"); out.flush()
def shiftkey():  # leftmost key of the row of « c »
    cy = s.keys["c"][1]; return min((v for v in s.keys.values() if abs(v[1]-cy) < 12), key=lambda v: v[0])
def popup(sh0):
    """What the accessibility tree lists beyond the keys: [label, x, y], rows top to bottom, left to right."""
    r = []
    for i, l, f, v in s.ax():
        if not l or f.get("width", 0) <= 0 or f["y"] < 90 or len(l) > 24: continue
        x, y, w = f["x"]+f["width"]/2, f["y"]+f["height"]/2, f["width"]
        if w < 70 and not any(abs(k[0]-x) < 1.5 and abs(k[1]-y) < 1.5 and n.lower() == l.lower() for n, k in s.keys.items()): r.append([l, round(x, 1), round(y, 1)])
    return sorted(r, key=lambda q: (round(q[2]/20), q[1]))
def cell(where, l, upper=False, lifts=3, cap=True, single=False):
    if f"{where}/{l}" in done: return
    if time.time()-T0 > LIMIT: print("TIME, stops before", where, l); sys.exit(3)
    guard()
    if l not in s.keys: put(dict(size=tag, where=where, key=l, note="no key")); return
    if base[0] is None or len(base[0]) > 45: fresh()
    x, y = s.keys[l][:2]; png = f"{C}/{where}-{l}.png"; blue = None; slow = where[:3] in ("deq", "esq"); first = 5.0 if slow else 4.2 if upper else 3.4
    for again in range(3):
        st = []; sh_ = shiftkey() if upper else None
        for t in range(lifts):
            if upper: st += [f"tap -x {sh_[0]:.1f} -y {sh_[1]:.1f}", "sleep 0.7"]
            st += [f"touch -x {x:.1f} -y {y:.1f} --down --up --delay {first if cap and t == 0 else 1.0}", "sleep 0.45"]
        if single: p = subprocess.Popen(["axe", *st[0].split(), "--udid", s.u], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        else: p = subprocess.Popen(["axe", "batch", "--udid", s.u] + [q for z in st for q in ("--step", z)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        extra = None
        if cap: time.sleep(1.5 + (1.3 if upper else 0)); s.shot(png); extra = popup(None)
        if cap and slow: s.shot(png[:-4] + "-late.png")
        o = p.communicate()[0]
        if single:
            for z in st[2::2]: time.sleep(.6); o += s.axe(*z.split()).stderr
        if "Another AXe" in o or "quarantine" in o: print("AXE BLOCKED at", where, l, o[-900:]); sys.exit(4)
        time.sleep(.5); txt = s.text() or ""
        got = txt[len(base[0]):] if txt.startswith(base[0]) else "FIELD " + txt
        base[0] = txt
        if cap: blue = highlight(png, s.screen)
        plain = got.lower() == l*lifts
        if p.returncode == 0 and not got.startswith("FIELD") and got and (not cap or plain or blue) and (not upper or got == got.upper()): break
        print("   again", where, l, repr(got), blue, p.returncode, o[-120:], flush=True); fresh()
    put(dict(size=tag, where=where, key=l, typed=got, lifts=lifts, blue=blue, ax=extra, at=s.keys[l], mode=s.mode)); open(donef, "a").write(f"{where}/{l}\n")
def back():
    if time.time()-T0 > LIMIT-60: print("TIME, stops before back"); sys.exit(3)
    W = s.screen["width"]
    for l in "eo":
        x, y = s.keys[l][:2]; far = x+300 if x+300 < W-15 else x-300
        for nm, pt in (("out of the menu, on its row", (far, y-74)), ("30 pt down", (x, y+30))):
            put(dict(size=tag, where="back", key=l, move=nm, typed=[s.hold(l, path=pt)[0] for _ in range(3)]))
    base[0] = None
TABLE = dict(fr="aeyuiocn", en="wertyuioasdghklzcn", es="euioasdlcn", de="euioasycn", deq="aou", esq="n", deqp="aou", esqp="n")
UP = dict(fr="ey", en="er", es="es", de="ey")
for step in steps:
    if step in done: continue
    if time.time()-T0 > LIMIT: print("REMAINS from", step); break
    lang, _, what = step.partition(":")       # fr:uics = letters; en:* = the whole table; en:up; en:rest; en:side; fr:back; fr:+aeo = two more lifts
    if getattr(s, "cur", None) != lang: s.lang(lang); s.cur = lang; base[0] = None; s.read(); s.shot(f"{C}/{lang}-keyboard.png")
    s.read(); print(step, s.mode, s.screen["width"], time.strftime("%T"), flush=True)
    if what == "back": back()
    elif what == "back2":
        for l in "eo":
            x, y = s.keys[l][:2]
            for d in (30, 36, 45, 64): put(dict(size=tag, where="back2", key=l, move=f"{d} pt down", key_height=s.keys[l][3], typed=[s.hold(l, path=(x, y+d))[0] for _ in range(3)]))
        base[0] = None
    elif what == "up":
        for l in UP[lang]: cell(f"{lang}-up", l, upper=True)
    elif what == "rest":
        for l in "abcdefghijklmnopqrstuvwxyzñäöüß":
            if l not in TABLE[lang] and l in s.keys: cell(f"{lang}-rest", l, lifts=1)
    elif what == "side":
        s.axe("rotate", "left"); time.sleep(3); s.open(); s.read(); base[0] = None
        for l in "eo": cell(f"{lang}-side", l, single=True)
        s.axe("rotate", "right"); time.sleep(3); s.open(); s.read(); base[0] = None
    elif what.startswith("+"):
        for l in what[1:]: cell(f"{lang}-more", l, lifts=2, cap=False)
    else:
        for l in (TABLE[lang] if what == "*" else what): cell(lang, l)
    open(donef, "a").write(step+"\n")
print("FIN", time.strftime("%T"), f"{time.time()-T0:.0f}s", flush=True)
