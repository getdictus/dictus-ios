"""cols.py IMG SCALE x0 x1 y0 y1 : mean luminance per point row of a column strip (pt), and its row steps >= 3"""
import sys,numpy as np
from PIL import Image
p=sys.argv[1]; s=int(sys.argv[2]); x0,x1,y0,y1=[int(float(v)*s) for v in sys.argv[3:7]]
L=np.asarray(Image.open(p).convert("RGB")).astype(float)@[.299,.587,.114]
c=L[y0:y1,x0:x1].mean(axis=1)
print(" ".join(f"{v:.0f}" for v in c[::s])); d=np.diff(c)
print("steps:",[(round((y0+i+1)/s,1),round(d[i],1)) for i in np.nonzero(abs(d)>=3)[0]])
