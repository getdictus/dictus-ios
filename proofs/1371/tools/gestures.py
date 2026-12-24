"""Slides and flicks on the two-symbol keys, docked iPad, French AZERTY (#1354).
python3 gestures.py <simulator> <portrait|landscape>. Same gestures before and after the fix.
Prints start, end, duration and the text typed by each gesture in a fresh field."""
import sys; from sess import *
s = attach(sys.argv[1]); print("host", s.host())
iv = s.find("inputView", 5); W, u = iv["width"], iv["width"]/11.4
g = grid(s, f"{S}/caps2/{s.name}/{sys.argv[2]}-gestures.png"); y = [r[0] for r in g[:4]]
# Row 3: shift 1.05, w x c v b n accent, then the two-symbol keys; row 1 of .?123: ten digits.
accent, comma, period = 7.55*u, 8.55*u, 9.55*u
def go(name, want, x, yy, dx, dy, page=False):
    s.host()
    if page: s.tap(W*.137, y[3]); time.sleep(.8)
    was = s.text() or ""
    if dx or dy:
        r = s.axe("drag", "--start-x", f"{x:.1f}", "--start-y", f"{yy:.1f}", "--end-x", f"{x+dx:.1f}", "--end-y", f"{yy+dy:.1f}", "--duration", ".25", "--steps", "20")
        if r.returncode: print(r.stderr[-200:])
    else: s.tap(x, yy)
    time.sleep(.6); now = s.text() or ""; got = now[len(was):] if now.startswith(was) else now
    print(f"{name}: ({x:.0f},{yy:.0f}) -> ({x+dx:.0f},{yy+dy:.0f}) .25 s: {got!r}, want {want!r} {'ok' if got == want else 'DIFFERENT'}", flush=True)
go("tap .", ".", period, y[2], 0, 0)
go("tap ,", ",", comma, y[2], 0, 0)
go("sideways . to ,", ",", period, y[2], -u, 0)
go("sideways , to .", ".", comma, y[2], u, 0)
go("diagonal . to ,", ",", period, y[2] - 10, -u, 20)
go("diagonal , to .", ".", comma, y[2] - 10, u, 20)
go("flick down .", "'", period, y[2] - 8, 0, 24)
go("flick down ,", "?", comma, y[2] - 8, 0, 24)
go("witness, ordinary keys 5 to 4", "4", 4.5*u, y[0], -u, 0, page=True)
go("witness, tap 5", "5", 4.5*u, y[0], 0, 0, page=True)
