"""#1423: two staggered fingers. duo.py <mini|13|phone> <tag> <new|-> parts... : played by ../duo/hid."""
import sys, os, json, time, shutil, re
sys.path.insert(0, "~/Library/Caches/k1387/m87"); from lib87 import *
import caps
H = "~/Library/Caches/k1387/code"; Q = "~/Library/Caches/k1387/duo"; T0 = time.time()
size, tag, new = sys.argv[1:4]; parts = sys.argv[4:]
DEV = {"mini": ("iPad-mini-A17-Pro", "iOS-26-5"), "13": ("iPad-Pro-13-inch-M5-12GB", "iOS-26-5"), "phone": ("iPhone-17", "iOS-27-2")}
C = f"{H}/caps2"; os.makedirs(C, exist_ok=True); out = open(f"{H}/fast20.jsonl", "a"); uf = f"{H}/k1387-{size}.udid"
def disk(n):
    f = shutil.disk_usage("/System/Volumes/Data").free / 1e9
    if f < n: sys.exit(f"STOP disk {f:.1f} GB")
def keyboards():
    sim("shutdown", s.u); g = f"{s.d}/Library/Preferences/.GlobalPreferences.plist"; d = plistlib.load(open(g, "rb"))
    d.update(AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic", KB]); plistlib.dump(d, open(g, "wb"), fmt=plistlib.FMT_BINARY); s.boot()
disk(30 if new == "new" else 25)
if new == "new":
    s = Pad(f"k1387-{size}", DEV[size][0], runtime=DEV[size][1]); open(uf, "w").write(s.u); s.setup(f"{H}/{tag}.app"); keyboards()
else:
    s = Pad(f"k1387-{size}", udid=open(uf).read().strip())
    if new != "=": sim("bootstatus", s.u, "-b"); s.install(f"{H}/{tag}.app"); keyboards(); time.sleep(8)
s.group = sim("get_app_container", s.u, APP, "group.solutions.pivi.dictus").stdout.strip()
if not s.group: sys.exit("no App Group: unsigned build")
P = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
def pref(*a): sim("spawn", s.u, "defaults", "write", P, *a)
pref("dictus.language", "-string", "fr"); pref("dictus.keyboardLayoutsByLanguage", "-dict")
key = re.search(r'autocorrectDebugLogging\s*=\s*"([^"]+)"', subprocess.run(["grep", "-rh", "static let autocorrectDebugLogging", open(f"{H}/worktree").read().strip()+"/DictusCore/Sources/DictusCore"], capture_output=True, text=True).stdout)
if key: pref(key[1], "-bool", "YES")
axe_ = s.axe
def patient(*a, t=60):
    """`axe` can take over a minute on a new simulator: tried again instead of ending the run."""
    for _ in range(4):
        try: return axe_(*a, t=t)
        except subprocess.TimeoutExpired: print("   axe took over 60 s", flush=True)
    sys.exit("axe does not answer")
s.axe = patient
ax_ = s.ax
def full_ax():
    """An empty accessibility tree (new simulator, busy Mac) is read again instead of ending the run."""
    for _ in range(12):
        r = ax_()
        if r: return r
        print("   empty tree, read again", flush=True); time.sleep(5)
    sys.exit("the accessibility tree stays empty")
s.ax = full_ax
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
if not host(): s.shot(f"{C}/none.png"); sys.exit("no Dictus")
f = f"{H}/keys.png"
for n in range(6):
    s.read()
    if KB not in s.mode: print('   Apple keyboard is back, Dictus asked again', flush=True); host(); s.read()
    s.shot(f)
    try: rows = caps.keycaps(f, int(s.screen["width"]), int(s.screen["height"])); caps.letters(rows, size, "azerty"); break
    except (StopIteration, IndexError): time.sleep(3)
else: sys.exit("no keyboard on screen")
s.grid = caps.letters(rows, size, "azerty"); s.grid[" "] = max(rows[-1], key=lambda c: c[2]); s.keys = dict(s.grid)
shutil.copy(f, f"{C}/{size}-{tag}-keyboard.png"); print("mode", s.mode, {k: tuple(map(round, s.keys[k][:2])) for k in "erp "}, flush=True)
def hid():
    """A new process per try: one kept after a two-finger lift lands the next two fingers together (seen in the log)."""
    p = subprocess.Popen([f"{Q}/hid/hid", s.u] + (["200", "330"] if size == "phone" else []), stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True); p.stdout.readline(); return p
BASE = text = s.text()
def taps(log):
    """The landings the keyboard received: [key, seconds since the first]. From Dictus's own Debug journal, `dt` after a landing."""
    r, at = [], 0
    for l in log:
        m = re.search(r"TJ TAP k=(\S+) .*dt=(\d+)", l)
        if m: at += int(m[2]) if r else 0; r.append([m[1], round(at/1000, 3)])
    return r
said = []
def restart():
    """The host launched again: its field is back to its first text, and Dictus is up again (its log says so)."""
    global text
    check(); n0 = len(s.log("", 100000)); sim("terminate", s.u, s.hostid); sim("launch", s.u, s.hostid); time.sleep(4); text = BASE; said.clear()
    if not any(f"mode={KB}" in q[1] for q in s.ax()) and not host(): sys.exit("no Dictus after a restart")
def check():
    """What the keyboard's log said the field holds, against the field itself."""
    if said:
        t = s.text(); print("   field", "agrees" if t == text else f"DIFFERS {t!r} log {text!r}", flush=True)
def field(log):
    """The text after the last change, from the log's mirror of the field (its last 24 characters, and its length)."""
    r = text
    for l in log:
        m = re.search(r'ev=key-\w+ .*mir="(.*)" mlen=(\d+)', l)
        if m: k = int(m[2]) - len(m[1]); r = r[:k] + m[1]
    return r
def play(steps, png=None, at=0):
    p = hid(); p.stdin.write(json.dumps(steps) + "\n"); p.stdin.flush()
    if png: time.sleep(at); s.shot(png)
    r = p.stdout.readline().strip(); p.stdin.close(); p.wait(20); return r
def settled(before, wait=2.5):
    """The log's new lines, once it has not grown for `wait` seconds: it is written with a delay."""
    n_, t = -1, time.time()
    while time.time() - t < wait + (4 if n_ <= 0 else 0):
        time.sleep(.2); log = s.log("", 100000)[before:]
        if len(log) != n_: n_, t = len(log), time.time()
    return log
def tries(log):
    """The log cut at each landing that comes more than 1.5 s after the one before: one piece per try."""
    r = [[]]
    for l in log:
        m = re.search(r"TJ TAP .*dt=(\d+|-)", l)
        if m and (m[1] == "-" or int(m[1]) > 1500) and any("TJ TAP" in q for q in r[-1]): r.append([])
        r[-1].append(l)
    return r
def xy(k): return list(s.grid[k][:2])
def one_finger(points): return [[t, "down", x, y] for x, y, t in points[:-1]] + [[points[-1][2], "up", *points[-1][:2]]]
TR = f"{s.group}/trace1387.log"; SEEN = 0; RAW = []
def fresh():
    """The trace's lines since the last call."""
    global SEEN, RAW
    L = open(TR).read().splitlines() if os.path.exists(TR) else []; RAW, SEEN = L[SEEN:], len(L); return RAW
def traced(times):
    """For each try, in ms after A's landing: the menu open, B landing and lifting with the menu's state then, A lifting. From the test build's trace."""
    r = []
    for l in fresh():
        a = l.split(); t, what, menu, f = float(a[0]), a[1], a[2], [x.split("@") for x in a[3:]]
        if what == "touchesBegan" and (not r or not r[-1]["down"]): r.append(dict(t=t, a=f[0][0], down=set(), menu=None, b=None, b_menu=None, b_up=None, b_up_menu=None, moves=0, a_up=None, a_up_menu=None, holds=[]))
        if not r: continue
        h = r[-1]; ms = round((t - h["t"])*1000)
        if what.startswith("hold-state"): h["holds"].append([ms, what])
        if "OPEN" in menu and h["menu"] is None: h["menu"] = ms
        for i, where in f:
            if what == "touchesBegan":
                h["down"].add(i)
                if i != h["a"]: h["b"], h["b_menu"] = ms, menu
            if what == "touchesMoved" and i != h["a"]: h["moves"] += 1
            if what in ("touchesEnded", "touchesCancelled"):
                h["down"].discard(i); k = "a_up" if i == h["a"] else "b_up"; h[k], h[k + "_menu"] = ms, menu + ("" if what == "touchesEnded" else " CANCELLED")
    for h in r: del h["down"], h["t"], h["a"]
    if len(r) != times: print("   TRACE", len(r), "for", times)
    return r
def go(name, steps, times, want, cap=None, **info):
    global text
    if len(text) > 60: restart()
    before = len(s.log("", 100000)); real, got, seen = [], [], []; time.sleep(1.2); fresh()
    for i in range(times):
        done = play(steps, f"{C}/{size}-{tag}-{name}.png" if cap and i == 0 else None, cap or 0); real.append(done[5:]); said.append(1)
        if not done.startswith("done"): print("   ", done)
        time.sleep(.6)
    for piece in tries(settled(before)):
        old, text = text, field(piece); seen.append(taps(piece))
        got.append(text[len(old):] if text.startswith(old) else f"FIELD {old!r} -> {text!r}")
    if len(got) != times: print("   PIECES", len(got), "for", times)
    if tag.startswith("t-"): info = dict(info, trace=traced(times))
    row = dict(size=size, tag=tag, gesture=name, tries=times, typed=got, want=want, landed=seen, **info); print("  ", json.dumps(row, ensure_ascii=False), flush=True)
    out.write(json.dumps(dict(row, steps=steps, sent_at=real, raw=RAW), ensure_ascii=False) + "\n"); out.flush()
A = "e"
def pair(b, d, up): e, q = xy(A), xy(b); return [[0, "down", *e], [d, "down", *e, *q], [up, "up", *e, *q]]
def tap(b, d, long, up): e, q = xy(A), xy(b); return [[0, "down", *e], [d, "down", *e, *q], [d + long, "down", *e], [up, "up", *e]]
DELAYS = (.05, .15, .3, .4, .45, .48)
def seq1():
    """A holds « e », B lands on another key `d` seconds later, before the hold's 0.5 s."""
    for d in DELAYS: go(f"1-stays-{d}", pair("r", d, 1.5), 5, "er", 1.0 if d == .48 else None, delay=d, b="r, stays down, both lift at 1.5 s")
    for d in (.3, .48): go(f"1-tap-{d}", tap("r", d, .08, 1.5), 5, "er", 1.0 if d == .48 else None, delay=d, b="r, a tap of 0.08 s, then A lifts at 1.5 s")
    go("1-far-0.3", pair("p", .3, 1.5), 5, "ep", delay=.3, b="p, stays down, both lift at 1.5 s")
def edge():
    """Around the hold's own 0.5 s."""
    for d in (.5, .54, .6): go(f"edge-{d}", tap("r", d, .08, 1.5), 5, "er or é", delay=d, b="r, a tap of 0.08 s, then A lifts at 1.5 s")
def seq2():
    """A holds « e », its menu opens, then B taps, or lands and slides, and A lifts."""
    w = "é" if size != "phone" else "e"
    go("2-control", [[0, "down", *xy(A)], [2.2, "up", *xy(A)]], 3, w, 1.4, b="none")
    go("2-tap-p", tap("p", 1.4, .1, 2.6), 5, w, 1.8, delay=1.4, b="p, a tap of 0.1 s")
    go("2-tap-r", tap("r", 1.4, .1, 2.2), 5, w, delay=1.4, b="r, a tap of 0.1 s")
    go("2-stays-p", pair("p", 1.4, 2.0), 5, w, delay=1.4, b="p, lifts with A")
def pinch():
    """Last, because iPadOS can take it for the pinch that floats the keyboard."""
    w = "é"
    e, (x, y) = xy(A), xy("p")
    go("2-slide-p", [[0, "down", *e], [1.4, "down", *e, x, y]] + [[1.45 + .03*i, "down", *e, x - 40*i, y - 4*i] for i in range(1, 11)] + [[1.9, "down", *e], [2.3, "up", *e]], 5, w, delay=1.4, b="p, slides 400 pt left, 40 up, lifts first")
def one():
    e = xy(A); w, h = s.grid[A][2:4]
    go("hold", one_finger([e + [0], e + [1.8]]), 3, {"mini": "é", "13": "ê", "phone": "e"}[size], 1.4)
    go("tap", one_finger([e + [0], e + [.08]]), 3, "e")
    time.sleep(2); x, y = e; steps = [[x - w*i/10, y - (h/2 + 20)*i/10, 1.4 + .03*i] for i in range(1, 11)]
    go("slide", one_finger([e + [0]] + steps + [steps[-1][:2] + [2.1]]), 3, "the accent up and left", 1.85)
def fine():
    """Sequence 1 again at two delays, for the tool as corrected."""
    for d in (.15, .3, .45): go(f"1-stays-{d}", pair("r", d, 1.5), 5, "er", delay=d, b="r, stays down, both lift at 1.5 s")
    for d in (.3, .45): go(f"1-tap-{d}", tap("r", d, .08, 1.5), 5, "er", delay=d, b="r, a tap of 0.08 s, then A lifts at 1.5 s")
def fast6():
    """The sentence missed once on the fix, six times."""
    global text
    w = " demain on mange une pomme"; 
    for k in range(6):
        restart(); steps, t = [], 0
        for i in range(0, len(w) - 1, 2):
            a, b = xy(w[i]), xy(w[i+1])
            if w[i] == w[i+1]: steps += [[t, "down", *a], [t + .05, "up", *a], [t + .1, "down", *b], [t + .15, "up", *b]]
            else: steps += [[t, "down", *a], [t + .06, "down", *a, *b], [t + .11, "down", *a], [t + .12, "up", *a]]
            t += .18
        fresh(); before = len(s.log("", 100000)); play(steps); log = settled(before); old, text = text, field(log); got = text[len(old):]; said.append(1)
        L = fresh(); count = lambda q: sum(len(l.split()) - 3 for l in L if l.split()[1] == q)
        row = dict(size=size, tag=tag, gesture="fast6", want=w, typed=got, same=got == w, sent=len(w), began=count("touchesBegan"), ended=count("touchesEnded"), cancelled=count("touchesCancelled"), menu_open=sum("OPEN" in l for l in L), landed=len(taps(log)))
        print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(dict(row, raw=L), ensure_ascii=False) + "\n"); out.flush()
def fast20():
    """The missed sentence, with its own delays: four passes, the first one right after the simulator's restart."""
    global text
    w = " demain on mange une pomme"; app = sim("get_app_container", s.u, APP).stdout.strip()
    built = plistlib.load(open(f"{app}/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist", "rb"))["GitCommitSHA"]
    want = {"t-fix": "97ce97123", "t-dev": "119f44896"}[tag]
    if built != want: sys.exit(f"wrong build {built} for {tag}")
    grid = {k: [round(v, 1) for v in s.grid[k][:2]] for k in set(w)}; print("   build installed", built, flush=True)
    for k in range(4):
        guard(); restart(); steps, t = [], 0
        for i in range(0, len(w) - 1, 2):
            a, b = xy(w[i]), xy(w[i+1])
            if w[i] == w[i+1]: steps += [[t, "down", *a], [t + .05, "up", *a], [t + .1, "down", *b], [t + .15, "up", *b]]
            else: steps += [[t, "down", *a], [t + .06, "down", *a, *b], [t + .11, "down", *a], [t + .12, "up", *a]]
            t += .18
        fresh(); before = len(s.log("", 100000)); l0 = os.getloadavg()[0]; done = play(steps); l1 = os.getloadavg()[0]; log = settled(before); real = s.text() or ""
        got = real[len(BASE):] if real.startswith(BASE) else "FIELD " + real; mirror = field(log); L = fresh()
        count = lambda q: sum(len(l.split()) - 3 for l in L if l.split()[1] == q)
        row = dict(size=size, tag=tag, build=built, session=os.environ.get("SESSION"), gesture="fast20", at=time.strftime("%H:%M:%S"), after_restart=k == 0, want=w, typed=got, same=got == w, sent=len(w), began=count("touchesBegan"), ended=count("touchesEnded"), cancelled=count("touchesCancelled"), menu_open=sum("OPEN" in l for l in L), logged=len(taps(log)), load=[round(l0, 1), round(l1, 1)])
        print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(dict(row, mirror=mirror, grid=grid, steps=steps, sent_at=done[5:], taps=taps(log), raw=L), ensure_ascii=False) + "\n"); out.flush()
        text = BASE; said.clear()
def side():
    """One finger: the same slide sideways, one key to the right, from four heights of the key."""
    for k in "eu"[:1 if size == "13" else 2]:
        x, y = xy(k); w, h = s.grid[k][2:4]
        for f in (.05, .25, .75, .95):
            Y = y - h/2 + h*f; steps = [[x + w*i/10, Y, 1.4 + .03*i] for i in range(1, 11)]
            go(f"side-{k}-{f}", one_finger([[x, Y, 0]] + steps + [[x + w, Y, 2.0]]), 3, k, 1.8 if f == .05 else None, start=f)
def fast():
    """Letters two by two: the second lands `gap` after the first, both down `both`, then the second or both lift."""
    global text
    for words in ("demain on mange une pomme", "elle est en retard", "je pense que cette note est bonne"):
        for gap, both, last in ((.06, .05, .01), (.09, .04, .03), (.04, .06, .02)):
            restart(); steps, t = [], 0
            w = " " + words
            for i in range(0, len(w) - 1, 2):
                a, b = xy(w[i]), xy(w[i+1])
                if w[i] == w[i+1]: # one key cannot hold two fingers
                    steps += [[t, "down", *a], [t + .05, "up", *a], [t + .1, "down", *b], [t + .15, "up", *b]]
                else:
                    steps += [[t, "down", *a], [t + gap, "down", *a, *b]]
                    steps += [[t + gap + both, "down", *a], [t + gap + both + last, "up", *a]] if last else [[t + gap + both, "up", *a, *b]]
                t += gap + both + last + .06
            if len(w) % 2: a = xy(w[-1]); steps += [[t, "down", *a], [t + .06, "up", *a]]
            before = len(s.log("", 100000)); play(steps); log = settled(before); old, text = text, field(log); got, seen = text[len(old):], taps(log); said.append(1); row = dict(size=size, tag=tag, gesture="fast", want=w, typed=got, same=got == w, gap=gap, both=both, second_lifts_first=bool(last), landed=len(seen), sent=len(w))
            print("  ", json.dumps(row, ensure_ascii=False), flush=True); out.write(json.dumps(dict(row, seen=seen), ensure_ascii=False) + "\n"); out.flush()
os.makedirs(f"{H}/vid", exist_ok=True); mp4 = f"{H}/vid/{size}-{tag}-{'-'.join(parts)}-{os.environ.get('SESSION')}.mp4"
rec = subprocess.Popen(["xcrun", "simctl", "io", s.u, "recordVideo", "--codec", "h264", "--force", mp4], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(2)
try:
    for p in parts: globals()[p]()
finally: rec.send_signal(2); rec.wait(60)
w_ = int(sh("magick", "identify", "-format", "%w", f).stdout) / s.screen["width"]
at = [f"{int((s.grid[k][0] - .3*s.grid[k][2])*w_)},{int(s.grid[k][1]*w_)}" for k in "erp"]
fr = sh(f"{H}/frames", mp4, *at, t=600).stdout; open(mp4[:-4] + ".frames", "w").write(fr); print("   video", len(fr.splitlines()), "changes", at, flush=True)
check()
print("DUO-DONE", size, tag, f"{time.time()-T0:.0f}s", flush=True)
