"""measure.py REC.png pad|phone : what the recording pills draw outside their shape.
Pill boxes come from the glyphs: the green check is centred in its pill, the cross mirrors it by
the bar's margins. Background of a row = median of that row over the middle fifth of the screen.
delta = luminance - background, 0-255. "out" = outside the capsule by > 1.5 pt (> 8 pt on the
iPhone's check, whose green ring is 6 pt out), up to 40 pt away, inside the keyboard."""
import sys, numpy as np
from PIL import Image
path, kind = sys.argv[1:3]
im = np.asarray(Image.open(path).convert("RGB")).astype(float); H, Wd, _ = im.shape
s = 2 if kind == "pad" else 3
pw, ph = ((72, 46) if kind == "pad" else (56, 36)); pw *= s; ph *= s
L = im @ [.299, .587, .114]
r, g, b = im[..., 0], im[..., 1], im[..., 2]
green = (g - np.maximum(r, b) > 60)
green[:H // 3] = False; green[:, :Wd - int(110 * s)] = False
ys, xs = np.nonzero(green)
if len(ys) == 0: sys.exit("no green check")
# glyph = the green within the pill core; the ring is further out
yc0, xc0 = np.median(ys), np.median(xs)
core = (abs(ys - yc0) < ph * .3) & (abs(xs - xc0) < pw * .3)
gx = (xs[core].min() + xs[core].max() + 1) / 2; gy = (ys[core].min() + ys[core].max() + 1) / 2
print(f"check glyph px x {xs[core].min()}-{xs[core].max()} y {ys[core].min()}-{ys[core].max()} centre pt ({gx/s:.2f},{gy/s:.2f})")
bg = np.median(L[:, int(Wd * .4):int(Wd * .6)], axis=1, keepdims=True); D = L - bg
if kind == "pad": margin_l = Wd - (gx + pw / 2); lx = margin_l + pw / 2
else: lx = 12 * s + pw / 2
Y, X = np.mgrid[0:H, 0:Wd]
def dist(cx, cy):  # signed distance to the capsule, px
    half = (pw - ph) / 2; dx = np.maximum(abs(X + .5 - cx) - half, 0); return np.hypot(dx, Y + .5 - cy) - ph / 2
top_limit = int(gy - ph / 2 - 12 * s)
for name, cx in (("cross", lx), ("check", gx)):
    d = dist(cx, gy); near = 8 if (name == "check" and kind == "phone") else 1.5
    ring = (d > near * s) & (d < 40 * s)
    x0, x1 = int(cx - 6 * s), int(cx + 6 * s); t = int(gy - ph / 2); bt = int(gy + ph / 2)
    up = [D[t - k, x0:x1].mean() for k in range(1, 14 * s)]
    dn = [D[bt + k, x0:x1].mean() for k in range(0, 40 * s)]
    sg = 1 if name == "cross" else -1; ex = int(cx + sg * pw / 2)
    side = [D[int(gy) - s:int(gy) + s, ex + sg * k].mean() for k in range(1, 40 * s)]
    f = lambda v: " ".join(f"{x:.1f}" for x in v[::s])
    print(f"[{name}] centre ({cx/s:.1f},{gy/s:.1f})")
    print("  above, per pt outward :", f(up)); print("  below, per pt outward :", f(dn)); print("  inner side, per pt    :", f(side))
    jump = np.abs(np.diff(L[t - 14 * s:t - 1, x0:x1].mean(axis=1))); k = jump.argmax()
    print(f"  sharpest row step above the pill: {jump[k]:.1f} at {(gy - ph/2 - (t - 14*s + k + 1)) / s:.2f} pt above its top")
    m = ring & (Y > t) # beside and below: always inside the keyboard
    print(f"  out, beside and below: min {D[m].min():.1f} max {D[m].max():.1f}, px over 2: {(abs(D[m])>2).sum()}")
