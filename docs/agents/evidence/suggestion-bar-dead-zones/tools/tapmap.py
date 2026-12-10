#!/usr/bin/env python3
# tapmap.py: taps a grid over the keyboard's suggestion bar and records what each tap did.
# Throwaway diagnostic, not product code.
#   tapmap.py <udid> <probe-data-dir> <out.json> --text TEXT --retype X,Y --x0 --x1 --y0 --y1 --step
import argparse, json, subprocess, sys, time, os
p = argparse.ArgumentParser()
p.add_argument("udid"); p.add_argument("data"); p.add_argument("out")
p.add_argument("--text", required=True)
p.add_argument("--retype", required=True, help="x,y of the key typing the text's last character")
p.add_argument("--x0", type=float, default=0); p.add_argument("--x1", type=float, default=402)
p.add_argument("--y0", type=float, required=True); p.add_argument("--y1", type=float, required=True)
p.add_argument("--step", type=float, default=4)
p.add_argument("--ystep", type=float, default=0)
p.add_argument("--hold", type=int, default=90)
p.add_argument("--settle", type=float, default=0.65)
p.add_argument("--unlearn", default="", help="group container: a tap keeping the typed word clears the learned words")
p.add_argument("--skip", default="", help="x0,y0,x1,y1 rectangle not to tap (the mic)")
a = p.parse_args()
here = os.path.dirname(os.path.abspath(__file__))
tapd = subprocess.Popen([os.path.join(here, "..", "bin", "hosttapd"), a.udid, "402", "874"],
                        stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
state_path = os.path.join(a.data, "Documents", "state.txt")
def state():
    for _ in range(5):
        try:
            c, kb, first, text = open(state_path).read().split("\t", 3)
            return int(c), text
        except Exception:
            time.sleep(0.03)
    return -1, ""
def tap(x, y, hold=None):
    tapd.stdin.write(f"{x} {y} {hold or a.hold}\n"); tapd.stdin.flush(); tapd.stdout.readline()
def wait_text(want, timeout=3.0):
    t = time.time()
    while time.time() - t < timeout:
        if state()[1] == want: return True
        time.sleep(0.05)
    return False
rx, ry = map(float, a.retype.split(","))
GROUP_PLIST = os.path.join(a.unlearn, "Library/Preferences/group.solutions.pivi.dictus.plist") if a.unlearn else ""
def unlearn():
    for k in ["dictus.userDictionary", "dictus.userDictionary.pending", "dictus.userDictionary.lastUsed", "dictus.userDictionary.casing"]:
        subprocess.run(["xcrun", "simctl", "spawn", a.udid, "defaults", "delete", GROUP_PLIST, k], capture_output=True)
    subprocess.run(["xcrun", "simctl", "spawn", a.udid, "notifyutil", "-p", "kbprobe.reappear"])
    time.sleep(2.2)
def reset():
    for attempt in range(4):
        subprocess.run(["xcrun", "simctl", "spawn", a.udid, "notifyutil", "-p", "kbprobe.resetshort"])
        if not wait_text(a.text[:-1]): continue
        time.sleep(0.25)
        tap(rx, ry)
        if wait_text(a.text):
            time.sleep(0.5)  # the keyboard recomputes its suggestions
            return True
    return False
skip = tuple(map(float, a.skip.split(","))) if a.skip else None
if state()[1] != a.text: reset()
results = []
xs = []; x = a.x0
while x <= a.x1 + 1e-6: xs.append(round(x, 2)); x += a.step
ys = []; y = a.y0
while y <= a.y1 + 1e-6: ys.append(round(y, 2)); y += (a.ystep or a.step)
t0 = time.time()
STOP = os.path.join(here, "STOP")
for y in ys:
    if os.path.exists(STOP): print("stopped"); break
    for x in xs:
        if skip and skip[0] <= x <= skip[2] and skip[1] <= y <= skip[3]:
            results.append({"x": x, "y": y, "r": "skipped"}); continue
        c0, _ = state()
        tap(x, y)
        t = time.time(); text = a.text
        while time.time() - t < a.settle:
            c, text = state()
            if c != c0 and text != a.text: break
            time.sleep(0.04)
        time.sleep(0.12)
        text = state()[1]
        if text == a.text:
            results.append({"x": x, "y": y, "r": "none"})
        else:
            kind = "key" if text.startswith(a.text) and len(text) == len(a.text) + 1 and not text[-1].isspace() else "text"
            results.append({"x": x, "y": y, "r": kind, "text": text})
            if a.unlearn and text.strip() == a.text: unlearn()
            if not reset():
                print("reset failed at", x, y, repr(state()[1]), file=sys.stderr); sys.exit(1)
    done = sum(1 for _ in results)
    print(f"y={y} done {done}/{len(xs)*len(ys)} {time.time()-t0:.0f}s", flush=True)
    json.dump({"args": vars(a), "results": results}, open(a.out, "w"))
tapd.stdin.close()
