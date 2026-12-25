"""trackpad.py <name>: the space bar's trackpad on a 5-line text, caret in the middle of line 3. Each finger path 3 times,
then the caret's line and column, from the host's own log. Same probe and same finger path every time."""
import sys, datetime; from sess import *
s = attach(sys.argv[1]); warm(s); C = f"{S}/caps/{s.name}/trackpad"
def carets(t0):
    o = sim("spawn", s.u, "log", "show", "--style", "compact", "--start", t0, "--predicate", 'subsystem == "kbprobe" AND eventMessage CONTAINS "caret"', t=90).stdout
    return re.findall(r"line=(\d+) col=(\d+)", o)
for label, dx, dy in (("slant -60 +30", -60, 30), ("straight down +30", 0, 30), ("straight left -60", -60, 0)):
    for n in (1, 2, 3):
        up = s.host("-lines"); iv = s.find("inputView", 5); t0 = time.strftime("%Y-%m-%d %H:%M:%S"); time.sleep(1.1)
        x, y = iv["x"] + iv["width"]*.48, iv["y"] + iv["height"] - 55
        if n == 1: s.shot(f"{C}-{label.split()[0]}{dx}-before.png")
        r = s.axe("drag", "--start-x", f"{x:.0f}", "--start-y", f"{y:.0f}", "--end-x", f"{x+dx:.0f}", "--end-y", f"{y+dy:.0f}", "--hold", "0.8", "--duration", "0.5", "--steps", "30"); time.sleep(1.2)
        c = carets(t0); print(label, n, "dictus", up, "start line 3 col 13 -> end", c[-1] if c else "no move", "path", c[:14], r.stderr[-120:].strip(), flush=True)
        if n == 1: s.shot(f"{C}-{label.split()[0]}{dx}-after.png")
