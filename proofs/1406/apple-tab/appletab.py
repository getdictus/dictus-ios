"""Apple's French keyboard on the 13" iPad: does space, return or tab correct the word before it? Three runs each.
appletab.py <name> <word>..."""
import sys; from sess import *
s = Sim(sys.argv[1], udid=open(f"{S}/{sys.argv[1]}.udid").read().strip()); C = f"{S}/caps/appletab"
c = lambda f: (f["x"] + f["width"]/2, f["y"] + f["height"]/2)
print("OS", sim("getenv", s.u, "SIMULATOR_RUNTIME_VERSION").stdout.strip())
def launch(first=False):
    for _ in range(4):
        sim("terminate", s.u, s.hostid); r = sim("launch", s.u, s.hostid)
        end = time.time() + (40 if first else 12)
        while time.time() < end and s.text() is None: time.sleep(.5)
        time.sleep(1.5)
        if first: print("launch", r.returncode, r.stderr[-150:], "text", s.text(), flush=True); s.shot(C + "/launch.png")
        if s.isapple() and s.apple(): return True
        iv = s.find("inputView", 2)
        if iv and "apple26" in s.name: return True   # Apple is the only keyboard there
        if iv and "apple26" not in s.name:   # Dictus is up: hold its globe, pick French
            x, y = iv["width"]*.04, iv["y"] + iv["height"] - 36
            s.batch(f"touch -x {x} -y {y} --down", "sleep 1.6", f"touch -x {x} -y {y} --up"); time.sleep(.6)
            m = next((q for q in s.ax() if q[1].startswith("Fran") and q[2].get("width", 0) > 0), None)
            if m: s.tap(*c(m[2])); time.sleep(2.5)
            if s.isapple(): return True
        f = s.find("Continuer", .5)
        if f: s.tap(*c(f)); time.sleep(1.5)
    return False
print("apple keyboard", ok := launch(True)); s.shot(C + "/apple-keyboard.png")
if not ok: sys.exit([q[:2] for q in s.ax() if q[1]][:60])
T = [q for q in s.ax() if q[2].get("y", 0) > 850 and q[2].get("width", 0) > 0]
print("keys", len(T)) or ([(q[0], q[1], round(q[2]["x"]), round(q[2]["y"]), round(q[2]["width"])) for q in T])
def key(*names):
    for q in T:
        if q[1].lower() in names or q[0].lower() in names: return c(q[2])
K = {"space": key("espace", "space") or (515.75, 1325.5), "return": key("retour", "return"), "tab": key("tab", "tabulation", "tabulateur")}
print(K, flush=True)
if None in K.values(): sys.exit("a key is missing")
for w in sys.argv[2:]:
    for k in ("space", "return", "tab"):
        for n in range(3):
            if not launch(): print("no apple keyboard"); continue
            s.tap(*K["space"]); time.sleep(.5)
            for ch in w: s.tap(*key(ch)); time.sleep(.12)
            time.sleep(.8); b = s.text()
            if n == 0: s.shot(f"{C}/{w}-{k}-before.png")
            s.tap(*K[k]); time.sleep(1); a = s.text()
            if n == 0: s.shot(f"{C}/{w}-{k}-after.png")
            print(f"  {w} + {k} #{n+1}: {b!r} -> {a!r}", flush=True)
