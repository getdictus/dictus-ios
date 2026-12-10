# measure.py <trail.png> <baseline.png> x,y ... — 5x5 median of trail and baseline at each point,
# then solves observed = a*C + (1-a)*B per channel over every pair of points whose baselines differ.
import sys, itertools
import numpy as np
from PIL import Image
t = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(float)
b = np.asarray(Image.open(sys.argv[2]).convert('RGB')).astype(float)
pts = [tuple(map(int, p.split(','))) for p in sys.argv[3:]]
def med(img, x, y):
    return np.median(img[y-2:y+3, x-2:x+3].reshape(-1, 3), axis=0)
rows = []
for x, y in pts:
    o, bg = med(t, x, y), med(b, x, y)
    rows.append((o, bg))
    print(f"({x},{y}) trail={o.astype(int).tolist()} #{''.join('%02X'%int(v) for v in o)}  base={bg.astype(int).tolist()} #{''.join('%02X'%int(v) for v in bg)}")
sol = []
for (o1, b1), (o2, b2) in itertools.combinations(rows, 2):
    d = b1 - b2
    if np.all(np.abs(d) >= 15):
        a = 1 - (o1 - o2) / d
        C = (o1 - (1 - a) * b1) / a
        sol.append((a, C))
if sol:
    A = np.array([s[0] for s in sol]); Cs = np.array([s[1] for s in sol])
    print("pairs", len(sol))
    print("alpha per channel (median):", np.round(np.median(A, axis=0), 3), "overall", round(float(np.median(A)), 3))
    print("colour per channel (median):", np.round(np.median(Cs, axis=0), 1))
    # Refit with a single alpha shared by the channels (least squares over all points)
    a = float(np.median(A))
    C = np.median([(o - (1 - a) * bg) / a for o, bg in rows], axis=0)
    print(f"single alpha {a:.3f}: colour {np.round(C,1).tolist()} #{''.join('%02X'%int(round(min(255,max(0,v)))) for v in C)}")
