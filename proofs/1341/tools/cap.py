#!/usr/bin/env python3
"""cap.py <slug>: Apple's keyboard on the booted simulator run/<slug>/udid, upright and turned:
letters, shift, .?123 and #+= pages. For each: a full-resolution PNG and the keys' accessibility
frames (JSON). Waits on the accessibility tree, not on fixed sleeps."""
import json, os, subprocess, sys, time
S = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
O = f"{S}/run/{sys.argv[1]}"; U = open(f"{O}/udid").read().strip()
def sh(*a, t=60): return subprocess.run(a, capture_output=True, text=True, timeout=t)
def tree():
    for _ in range(4):
        r = sh("axe", "describe-ui", "--udid", U)
        if r.returncode == 0 and r.stdout.strip(): return json.loads(r.stdout)
        time.sleep(1)
    raise SystemExit("no accessibility tree: " + r.stderr[:200])
def nodes(t):
    for n in t if isinstance(t, list) else [t]:
        yield n; yield from nodes(n.get("children") or [])
def keys():
    out = []; screen = None
    for n in nodes(tree()):
        f, l = n.get("frame") or {}, (n.get("AXLabel") or "")
        if n.get("type") == "Application" and not screen: screen = (f["width"], f["height"])
        if "sceneOrient=" in l: out.insert(0, dict(label="STATE", text=l))
        elif f: out.append(dict(label=l, x=f["x"], y=f["y"], w=f["width"], h=f["height"], type=n.get("type")))
    return screen, out
def wait(pred, what, s=30):
    end = time.time() + s
    while True:
        r = keys()
        if pred(*r): return r
        if time.time() > end: raise SystemExit("timeout: " + what)
        time.sleep(.5)
def has(ks, *names): return any(k["label"] in names for k in ks)
def tap(ks, *names, last=False):
    m = [k for k in ks if k["label"] in names]
    if not m: print("  absent:", names, [k["label"] for k in ks][-14:]); return False
    k = m[-1 if last else 0]
    r = sh("axe", "tap", "-x", str(k["x"] + k["w"] / 2), "-y", str(k["y"] + k["h"] / 2), "--udid", U)
    if r.returncode: print("  tap failed", r.stderr[:150])
    return True
def shot(name, *expect):
    # The page has changed once one of its own keys is in the tree; .4 s ends the key's animation.
    sc, ks = wait(lambda s, k: has(k, *expect), name); time.sleep(.4)
    sh("xcrun", "simctl", "io", U, "screenshot", f"{O}/{name}.png")
    json.dump(dict(screen=sc, keys=ks), open(f"{O}/{name}.json", "w"), ensure_ascii=False, indent=0)
    print(name, sc, len(ks), "elements", flush=True); return ks
for pose in ("portrait", "landscape"):
    sh("xcrun", "simctl", "terminate", U, "study.kbprobe")
    if pose == "landscape": r = sh("axe", "rotate", "left", "--udid", U); print(r.stdout.strip(), r.stderr.strip()[:200])
    sh("xcrun", "simctl", "launch", U, "study.kbprobe")
    time.sleep(2); sc, k0 = wait(lambda s, k: has(k, "a"), "keyboard")
    if has(k0, "Continue", "Continuer"): tap(k0, "Continue", "Continuer"); time.sleep(1.5)  # iPadOS's own keyboard tips
    ks = shot(f"{pose}-letters", "a")
    if tap(ks, "majuscule"): shot(f"{pose}-shift", "A")
    if tap(ks, "nombres"):
        k2 = shot(f"{pose}-123", "€", "[")
        if tap(k2, "symboles", "plus de symboles", "majuscule"): shot(f"{pose}-symbols", "§", "£", "~")
sh("axe", "rotate", "right", "--udid", U)
