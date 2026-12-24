import sys; from sess import *
name, dev, app = sys.argv[1:4]
s = Sim(name, dev, runtime="iOS-26-5"); open(f"{S}/{name}.udid","w").write(s.u); s.setup(app); C = f"{S}/caps2/{name}"; os.makedirs(C, exist_ok=True)
warm(s)
def go(o):
    for kind in ("text", "url", "email", "web"):
        a = [] if kind == "text" else ["-kbtype", kind]
        ok = s.host(*a); iv = s.find("inputView", 5); W = iv["width"]; time.sleep(.5)
        g = grid(s, f"{C}/{o}-{kind}-letters.png"); y = [r[0] for r in g[:4]]
        P = f"{C}/{o}-{kind}"; sh_x, sw_x = W*.045, W*.137
        dot = PERIOD[o]
        def tapdot(): s.tap(dot, y[3]); time.sleep(.5); return s.text()
        out = [ok, repr(s.text())]
        if kind != "text":
            s.tap(sh_x, y[2]); time.sleep(.8); s.shot(P + "-shift.png"); out.append("shift . " + repr(tapdot()))
            time.sleep(.5); s.tap(sw_x, y[3]); time.sleep(.8); s.tap(sh_x, y[2]); time.sleep(.8); s.shot(P + "-symbols.png"); out.append("#+= . " + repr(tapdot()))
            s.tap(W*.3, y[3]); time.sleep(.5); out.append("space " + repr(s.text()))
        else:
            s.tap(sh_x, y[2]); time.sleep(.8); s.shot(P + "-shift.png"); s.tap(sh_x, y[2]); time.sleep(.5)
            s.tap(sw_x, y[3]); time.sleep(.8); s.tap(sh_x, y[2]); time.sleep(.8); s.shot(P + "-symbols.png")
        print(o, kind, *out, flush=True)
# centre of the « . » key: bar's right end less half a letter pitch, in points
f = {"k4a-mini": {"portrait": 546 - 33, "landscape": 843 - 51}, "k4a-pro13": {"portrait": 739 - 45, "landscape": 987 - 60}}
PERIOD = f[name]
go("portrait"); turn(s, "left"); go("landscape")
print(*s.log("fieldPeriodKey", 3), sep="\n"); s.delete()
