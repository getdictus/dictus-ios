"""cmp.py <dirA> <dirB> : counts differing pixels, PNG by PNG, no tolerance."""
import os, subprocess, sys
def px(p):
    size = subprocess.run(["magick", "identify", "-format", "%w %h", p], capture_output=True, text=True, check=True).stdout
    w, h = map(int, size.split())
    return w, h, subprocess.run(["magick", p, "-alpha", "off", "-depth", "8", "rgb:-"], capture_output=True, check=True).stdout
a, b = sys.argv[1:3]; A = {f for f in os.listdir(a) if f.endswith(".png")}; B = {f for f in os.listdir(b) if f.endswith(".png")}
for f in sorted(A ^ B): print("MISSING", f)
total = 0
for f in sorted(A & B):
    wa, ha, da = px(f"{a}/{f}"); wb, hb, db = px(f"{b}/{f}")
    if (wa, ha) != (wb, hb): print("SIZE", f, wa, ha, wb, hb); total += 1; continue
    if da == db: print(f"{f}\t{wa}x{ha}\t0"); continue
    n = 0; x0 = y0 = 10**9; x1 = y1 = -1; m = 0
    for y in range(ha):
        ra, rb = da[y*wa*3:(y+1)*wa*3], db[y*wa*3:(y+1)*wa*3]
        if ra == rb: continue
        for x in range(wa):
            p, q = ra[3*x:3*x+3], rb[3*x:3*x+3]
            if p != q:
                n += 1; m = max(m, *(abs(i-j) for i, j in zip(p, q))); x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
    total += n; print(f"{f}\t{wa}x{ha}\t{n}\tbox {x0},{y0}-{x1},{y1}\tmax {m}/255")
print("TOTAL", total, "differing pixels over", len(A & B), "captures")
