"""cap.py setup <dev> <app> | install <dev> <app> | shots <dev> <outdir> : #1357 before/after captures.
One simulator per device, created here. The host app, its field and its text never change."""
import json, os, plistlib, subprocess, sys, time, sqlite3
S = os.path.dirname(os.path.abspath(__file__))
APP, KB, HOST, GROUP = "com.pivi.dictus", "com.pivi.dictus.keyboard", "test.capture.host", "group.solutions.pivi.dictus"
DEV = {"mini": "iPad-mini-A17-Pro", "13": "iPad-Pro-13-inch-M5-12GB", "iphone": "iPhone-17"}
def run(*a, check=True, t=180):
    r = subprocess.run(a, capture_output=True, text=True, timeout=t)
    if check and r.returncode: sys.exit(f"FAILED {a}: {r.stderr[-600:]}{r.stdout[-300:]}")
    return r.stdout.strip()
def sim(*a, **k): return run("xcrun", "simctl", *a, **k)
def udid(dev): return open(f"{S}/{dev}.udid").read().strip()
def boot(u):
    sim("boot", u, check=False); sim("bootstatus", u, "-b", t=400)
    sim("status_bar", u, "override", "--time", "9:41", "--batteryState", "charged", "--batteryLevel", "100")
def setup(dev, app):
    u = sim("create", "chore/1357-remove-unused-ipad-paths " + dev, "com.apple.CoreSimulator.SimDeviceType." + DEV[dev],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-5")
    open(f"{S}/{dev}.udid", "w").write(u)
    d = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{u}/data")
    p = f"{d}/Library/Preferences/.GlobalPreferences.plist"; os.makedirs(os.path.dirname(p), exist_ok=True)
    g = plistlib.load(open(p, "rb")) if os.path.exists(p) else {}
    g.update(AppleLanguages=["fr-FR", "en-GB"], AppleLocale="fr_FR", AppleKeyboardsExpanded=1,
             AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic", KB])
    plistlib.dump(g, open(p, "wb"))
    run("simslim", "on", u, "--keep", "com.apple.remindd", t=400); boot(u)
    sim("install", u, f"{S}/host/Host.app"); install(dev, app)
    # Full Access, in this simulator's own TCC database.
    db = sqlite3.connect(f"{d}/Library/TCC/TCC.db"); cols = [c[1] for c in db.execute("pragma table_info(access)")]
    v = dict(service="kTCCServiceKeyboardNetwork", client=APP, client_type=0, auth_value=2, auth_reason=2, auth_version=1,
             flags=0, indirect_object_identifier="UNUSED")
    v = {k: x for k, x in v.items() if k in cols}
    db.execute(f"insert or replace into access ({','.join(v)}) values ({','.join('?'*len(v))})", list(v.values())); db.commit(); db.close()
    sim("spawn", u, "launchctl", "kill", "TERM", "user/foreground/com.apple.tccd", check=False)
    print("ready", dev, u)
def install(dev, app):
    u = udid(dev); sim("terminate", u, HOST, check=False); sim("terminate", u, APP, check=False); sim("install", u, app, t=400)
    c = sim("get_app_container", u, APP, "app")
    print(run("plutil", "-p", f"{c}/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist"))
def tree(u): return json.loads(run("axe", "describe-ui", "--udid", u))
def find(n, test):
    if isinstance(n, list): return next((r for x in n if (r := find(x, test))), None)
    return n["frame"] if test(n) else find(n.get("children") or [], test)
def tap(u, p): run("axe", "tap", "-x", f"{p[0]:.0f}", "-y", f"{p[1]:.0f}", "--udid", u)
def host(u):
    """A fresh host and a fresh keyboard process, on the Dictus keyboard."""
    sim("terminate", u, HOST, check=False)
    for l in run("pgrep", "-fl", "DictusKeyboard", check=False).splitlines():
        if u in l: run("kill", "-TERM", l.split()[0], check=False)
    sim("launch", u, HOST); time.sleep(3)
    for _ in range(6):
        t = tree(u)
        lab = lambda *L: find(t, lambda n: n.get("AXLabel") in L)
        c = lab("Continue", "Continuer")
        if c: tap(u, (c["x"]+c["width"]/2, c["y"]+c["height"]/2)); time.sleep(2); continue
        # Apple's keyboard lists its keys in the tree; Dictus is one opaque element.
        if find(t, lambda n: n.get("AXUniqueId") == "inputView") and not lab("a", "A"): time.sleep(2); return t
        g = find(t, lambda n: n.get("AXLabel") in ("Next keyboard", "Clavier suivant"))
        if g: tap(u, (g["x"]+g["width"]/2, g["y"]+g["height"]/2))
        time.sleep(3)
    sys.exit("Dictus keyboard not shown")
def shots(dev, tag, only=None):
    import caps
    u = udid(dev); out = f"{S}/{tag}"; os.makedirs(out, exist_ok=True); t0 = time.time()
    for o in ([only] if only else ["portrait"] if dev == "iphone" else ["portrait", "landscape"]):
        t = host(u); w, h = (round(t[0]["frame"][k]) for k in ("width", "height"))
        if (w > h) != (o == "landscape"):
            run("axe", "rotate", "left" if o == "landscape" else "right", "--udid", u); t = host(u); w, h = h, w
        def shot(n):
            f = f"{out}/{dev}-{o}-{n}.png"; run("axe", "screenshot", "--udid", u, "--output", f)
            if o == "landscape": run("magick", f, "-rotate", "90", f)
        shot("1-letters")
        K = f"{S}/keys-{dev}-{o}.json"
        if not os.path.exists(K):
            r = caps.keycaps(f"{out}/{dev}-{o}-1-letters.png", w, h); print([len(x) for x in r])
            json.dump(dict(shift=r[-2][0], sym=r[-1][0 if dev == "iphone" else 1], ret=r[-1][-1] if dev == "iphone" else [r[-2][-1][0], r[-3][-1][1]] if dev == "13" else r[-3][-1]), open(K, "w"))
        k = json.load(open(K))
        tap(u, k["shift"]); time.sleep(1.2); shot("2-shift"); tap(u, k["shift"]); time.sleep(.8)
        tap(u, k["sym"]); time.sleep(1.2); shot("3-symbols1")
        if dev != "13": tap(u, k["shift"]); time.sleep(1.2); shot("4-symbols2")
        tap(u, k["sym"]); time.sleep(1.2)
        x, y = (f"{v:.0f}" for v in k["ret"][:2])
        p = subprocess.Popen(["axe", "touch", "-x", x, "-y", y, "--down", "--up", "--delay", "4", "--udid", u], stdout=subprocess.DEVNULL)
        time.sleep(2.8); shot("5-return-held"); p.wait(); time.sleep(1.2); shot("6-return-released")
        print(dev, o, tag, json.dumps(k), f"{time.time()-t0:.0f}s", flush=True)
def off(dev): sim("shutdown", udid(dev))
if __name__ == "__main__":
    globals()[sys.argv[1]](*sys.argv[2:])
