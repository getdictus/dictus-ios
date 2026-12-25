"""Heights of the docked keyboard at opening, turned hot both ways, and around the recording panel (#166).
heights.py <name> <tag>. The recording state is written to the App Group as the app does; nothing is recorded."""
import sys, threading; from sess import *
s = attach(sys.argv[1]); C = f"{S}/caps/{s.name}/{sys.argv[2]}-h"
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
def iv(): f = s.find("inputView", 4); return f and (f["y"], f["height"], f["width"])
def events(t0):
    o = sim("spawn", s.u, "log", "show", "--style", "compact", "--start", t0, "--predicate", 'subsystem == "kbprobe" AND eventMessage CONTAINS "KBPROBE kb"', t=90).stdout
    return [re.sub(r".*KBPROBE kb (\w+) .*inWindow=(\S+).*", r"\1 \2", l) for l in o.splitlines() if "KBPROBE kb" in l]
def now(): return time.strftime("%Y-%m-%d %H:%M:%S")
def status(v):
    sim("spawn", s.u, "defaults", "write", PL, "dictus.recordingHeartbeat", "-float", str(time.time() + 200))
    sim("spawn", s.u, "defaults", "write", PL, "dictus.dictationStatus", v); sim("spawn", s.u, "notifyutil", "-p", "com.pivi.dictus.statusChanged")
def show_panel():
    for _ in range(4):
        status("recording"); time.sleep(1.5)
        f = s.find("inputView", 4); p = f"{C}-probe.png"; s.shot(p)
        px = sh("magick", p, "-format", f"%[fx:p{{{int(f['width']*.4*2)},{int((f['y']+f['height']-55)*2)}}}.r]", "info:").stdout
        if px and float(px) < .95: return True
        status("idle"); time.sleep(2)
    return False
def declared(): return [re.sub(r".*(size=\S+ orientation=\S+ rows=\d+ grid=\S+ total=\S+).*", r"\1", l) for l in s.log("padGridHeight", 1)]
t = now(); s.host(); print("open", iv(), declared(), events(t), flush=True)
for d in ("portrait", "landscape", "portrait again"):
    if d != "portrait":
        t = now(); turn(s, "left" if d == "landscape" else "right"); print("turned to", d, iv(), declared(), events(t), flush=True); s.shot(f"{C}-{d.split()[-1]}-hot.png")
    a = iv(); t = now(); seen = show_panel(); b = iv(); s.shot(f"{C}-{d.replace(' ', '-')}-recording.png"); status("idle"); time.sleep(1.5); c = iv()
    print(d, "before / recording / after", a, b, c, "SAME" if a == b == c else "MOVED", "panel seen" if seen else "NO PANEL", "keyboard events", events(t), flush=True)
s.shot(f"{C}-end.png")
