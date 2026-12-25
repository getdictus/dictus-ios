"""#1387 before/after on Dictus. shots.py <mini|11|13> <before|after> <new|-> : one simulator, the same gestures."""
import sys, os, json, time, shutil
sys.path.insert(0, "~/Library/Caches/k1387/m87"); from lib87 import *
H = "~/Library/Caches/k1387/code"; T0 = time.time(); import caps
size, tag, new = sys.argv[1:4]; only = sys.argv[4:]
DEV = {"mini": "iPad-mini-A17-Pro", "11": "iPad-Air-11-inch-M4", "13": "iPad-Pro-13-inch-M5-12GB"}
C = f"{H}/caps/{tag}"; os.makedirs(C, exist_ok=True); out = open(f"{H}/{tag}.jsonl", "a"); uf = f"{H}/k1387-{size}.udid"
def keyboards():
    sim("shutdown", s.u); g = f"{s.d}/Library/Preferences/.GlobalPreferences.plist"; d = plistlib.load(open(g, "rb"))
    d.update(AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic", KB]); plistlib.dump(d, open(g, "wb"), fmt=plistlib.FMT_BINARY); s.boot()
guard(new == "new")
if new == "new":
    s = Pad(f"k1387-{size}", DEV[size], runtime="iOS-26-5"); open(uf, "w").write(s.u); s.setup(f"{H}/{tag}.app"); keyboards()
else:
    s = Pad(f"k1387-{size}", udid=open(uf).read().strip()); keyboards(); s.install(f"{H}/{tag}.app")
    s.group = sim("get_app_container", s.u, APP, "group.solutions.pivi.dictus").stdout.strip()
def host():
    for n in range(5):
        sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(4)
        for _ in range(4):
            s.read(); c = next((s.keys[q] for q in ("Continue", "Continuer") if q in s.keys), None)
            if c: s.tap(c[0], c[1]); time.sleep(1.5); continue
            if KB in s.mode: time.sleep(1); return True
            g = s.apple()
            if g: s.tap(g["x"]+g["width"]/2, g["y"]+g["height"]/2)
            time.sleep(2)
    return False
s.host = host
if not s.group: sys.exit("no App Group: unsigned build")
P = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
DEF = dict(fr="azerty", en="qwerty", es="qwerty", de="qwertz")
def locate(layout):
    s.read(); W, HH = int(s.screen["width"]), int(s.screen["height"]); f = f"{H}/keys.png"; s.shot(f)
    w, h = map(int, sh("magick", "identify", "-format", "%w %h", f).stdout.split())
    if (w > h) != (W > HH): print("screen", W, HH, "image", w, h); sh("magick", f, "-rotate", "90" if w < h else "-90", f)
    s.grid = caps.letters(caps.keycaps(f, W, HH), size, layout); s.keys = dict(s.grid)
def language(code, layout=None):
    sim("terminate", s.u, s.hostid)
    for l in sh("pgrep", "-fl", "DictusKeyboard").stdout.splitlines():
        if s.u in l: sh("kill", l.split()[0])
    sim("spawn", s.u, "defaults", "write", P, "dictus.language", "-string", code)
    a = ["-dict"] + ([code, layout] if layout else []); sim("spawn", s.u, "defaults", "write", P, "dictus.keyboardLayoutsByLanguage", *a)
    time.sleep(1); ok = s.host()
    if not ok: s.shot(f"{C}/none.png"); sys.exit("no Dictus")
    locate(layout or DEF[code]); print(code, layout, s.mode, "e at", s.keys["e"], f"{time.time()-T0:.0f}s", flush=True)
def put(where, key, move, r):
    row = dict(size=size, tag=tag, where=where, key=key, move=move, typed=r[0], blue=r[1]); print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(row, ensure_ascii=False)+"\n"); out.flush()
def lifted(where, k, name=""): s.shot(f"{C}/{size}-{where}-{k}{name}-lifted.png")
def held(where, k):
    for n in range(2):
        r = s.hold(k, png=f"{C}/{size}-{where}-{k}.png")
        if r[0]: break
        # Kept as evidence: the keyboard during that hold, and after it.
        shutil.copy(f"{C}/{size}-{where}-{k}.png", f"{C}/{size}-{where}-{k}-empty{n}.png"); s.shot(f"{C}/{size}-{where}-{k}-empty{n}-lifted.png"); m = s.mode; s.read(); now = s.mode; s.keys = dict(s.grid)
        print("   nothing typed, held again", where, k, "mode at start", m, "now", now, flush=True)
    lifted(where, k); put(where, k, "held, lifted in place", r)
def slides(where, k):
    x, y, w, h = s.keys[k]
    r = s.hold(k, path=(x-w, y-h/2-20)); lifted(where, k, "-slide"); put(where, k, "slid to the accent up and left", r)
    s.clean(); s.tap(x, y); time.sleep(.5); lifted(where, k, "-tap"); put(where, k, "tap", (s.typed(), None))
def downs(where, k):
    x, y = s.keys[k][:2]
    for d in (20, 30, 36): put(where, k, f"{d} pt below the middle", s.hold(k, path=(x, y+d)))
def portrait():
    language("fr"); held("fr", "e"); slides("fr", "e"); downs("fr", "e"); held("fr", "y"); held("fr", "a")
    s.clean(); s.tap(*s.keys["maj"][:2]); time.sleep(.9); x, y = s.keys["e"][:2]; p = s.bg("touch", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--down", "--up", "--delay", "2.2"); time.sleep(1.3); s.shot(f"{C}/{size}-fr-shift-e.png"); p.wait(); time.sleep(.6); lifted("fr-shift", "e"); put("fr", "E", "held, lifted in place", (s.typed(), None))
    language("de"); held("de", "s"); language("es"); held("es", "n")
    language("de", "qwerty"); held("de-qwerty", "a"); held("de-qwerty", "s"); language("en"); held("en", "a"); slides("en", "a")
    if size == "mini": language("en", "azerty"); held("en-azerty", "a")
def landscape():
    s.axe("rotate", "left"); time.sleep(3)
    language("fr"); held("fr-side", "e"); slides("fr-side", "e"); language("de"); held("de-side", "s"); language("es"); held("es-side", "n")
    s.axe("rotate", "right"); time.sleep(2)
def iso():
    language("de", "qwerty")
    for k in "aouaou":
        n = sum(f.startswith(f"{size}-de-qwerty-long-{k}") and "lifted" not in f for f in os.listdir(C)) + 1
        s.clean(); x, y = s.keys[k][:2]; p = s.bg("touch", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--down", "--up", "--delay", "4"); time.sleep(2.8)
        s.shot(f"{C}/{size}-de-qwerty-long-{k}{n}.png"); p.wait(); time.sleep(.6); lifted("de-qwerty-long", f"{k}{n}"); put("de-qwerty", k, "held 4 s, lifted in place", (s.typed(), None))
    x, y, w, h = s.keys["a"]; r = s.hold("a", path=(x+w, y-h/2-20)); lifted("de-qwerty", "a", "-slide"); put("de-qwerty", "a", "slid to the accent up and right", r)
def long(where, k, name=None, shift=False):
    """The same hold, 4 s, captured at 2.8 s: for a capture the first series took outside the hold."""
    n = name or k; s.clean()
    if shift: s.tap(*s.keys["maj"][:2]); time.sleep(.9)
    x, y = s.keys[k][:2]; p = s.bg("touch", "-x", f"{x:.1f}", "-y", f"{y:.1f}", "--down", "--up", "--delay", "4"); time.sleep(2.8)
    s.shot(f"{C}/{size}-{where}-{n}.png"); p.wait(); time.sleep(.6); lifted(where, n); put(where, n, "again, held 4 s, lifted in place", (s.typed(), None))
def redo():
    if tag == "after": language("fr"); long("fr", "e", "shift-e", shift=True); return
    language("fr"); long("fr", "a"); language("de"); long("de", "s")
    s.axe("rotate", "left"); time.sleep(3); language("es"); long("es-side", "n"); s.axe("rotate", "right"); time.sleep(2)
for part in (only or ["portrait", "landscape"]): globals()[part]()
print("SHOTS-DONE", size, tag, f"{time.time()-T0:.0f}s", flush=True)
