"""sheet.py <out.png> <cols> <png:x:y:width_pt>...: crops 430x300 pt above each key, labelled."""
import sys, subprocess
out, cols = sys.argv[1:3]; a = []
for i, q in enumerate(sys.argv[3:]):
    png, x, y, W = q.rsplit(":", 3); w = int(subprocess.run(["magick","identify","-format","%w",png],capture_output=True,text=True).stdout); sc = w/float(W); x, y = float(x), float(y)
    x0 = max(0, min(x-190, float(W)-380))
    a += ["(", png, "-alpha", "off", "-crop", f"{380*sc:.0f}x{215*sc:.0f}+{x0*sc:.0f}+{max(0,(y-190)*sc):.0f}", "+repage", "-resize", "620x", "-gravity", "NorthWest", "-font", "/System/Library/Fonts/Supplemental/Arial.ttf", "-pointsize", "20", "-fill", "red", "-annotate", "+4+2", png.split("/")[-1][:-4], ")"]
r = subprocess.run(["magick","montage"]+a+["-tile", f"{cols}x", "-geometry", "+4+4", "-background", "gray", out],capture_output=True,text=True); print(r.stderr[-500:])
