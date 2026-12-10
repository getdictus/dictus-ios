# classes.py <trail.png> <baseline.png> — pixels the trail covers, grouped by what lies under them.
# A pixel counts only when its 5x5 neighbourhood has the same baseline and the same trail value
# (interior of a flat area), so edges and anti-aliasing drop out. Then solves alpha and colour.
import sys
import numpy as np
from PIL import Image
ti = Image.open(sys.argv[1]); print("icc:", (ti.info.get('icc_profile') or b'')[:0] or ('present' if ti.info.get('icc_profile') else 'none'))
t = np.asarray(ti.convert('RGB')).astype(int)
b = np.asarray(Image.open(sys.argv[2]).convert('RGB')).astype(int)
H, W, _ = t.shape
x0, y0, x1, y1 = map(int, sys.argv[3].split(",")) if len(sys.argv) > 3 else (3, 1400, W - 3, H - 3)
diff = np.abs(t - b).sum(axis=2) > 12
groups = {}
for y in range(max(y0, 2), min(y1, H - 3)):
    for x in range(max(x0, 2), min(x1, W - 3)):
        if not diff[y, x]:
            continue
        bn = b[y-2:y+3, x-2:x+3].reshape(-1, 3); tn = t[y-2:y+3, x-2:x+3].reshape(-1, 3)
        if np.ptp(bn, axis=0).max() > 2 or np.ptp(tn, axis=0).max() > 2:
            continue
        key = tuple(b[y, x])
        groups.setdefault(key, []).append(tuple(t[y, x]))
rows = []
for k, v in sorted(groups.items(), key=lambda kv: -len(kv[1])):
    if len(v) < 5: continue
    m = np.median(np.array(v), axis=0)
    rows.append((np.array(k, float), m))
    print(f"under {k} n={len(v)} -> trail {m.astype(int).tolist()}")
# least squares over all classes: O = a*C + (1-a)*B  <=>  O = K + s*B with s = 1-a, K = a*C
for c in range(3):
    B = np.array([r[0][c] for r in rows]); O = np.array([r[1][c] for r in rows])
    s, K = np.polyfit(B, O, 1)
    a = 1 - s
    print(f"channel {'RGB'[c]}: alpha={a:.3f} colour={K/a:.1f}  residual max={np.abs(O-(K+s*B)).max():.2f}")
