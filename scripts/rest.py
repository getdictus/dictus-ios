"""rest.py IMG... : iPad bar at rest (y 824-876 pt). Largest luminance and colour gap from the middle of the bar:
around the menu pill (1.5-30 pt out), and in the strip between the bar and the first key row (y 875-883)."""
import sys,numpy as np
from PIL import Image
for p in sys.argv[1:]:
    a=np.asarray(Image.open(p).convert("RGB")).astype(float);s=2
    bg=np.median(a[826*s:874*s,300*s:330*s].reshape(-1,3),axis=0)   # empty part of the bar
    d=abs(a-bg).max(axis=2);Y,X=np.mgrid[0:a.shape[0],0:a.shape[1]]
    c=np.hypot(np.maximum(abs(X+.5-45*s)-13*s,0),Y+.5-850*s)-23*s
    halo=(c>1.5*s)&(c<30*s)&(Y>=825*s)&(Y<883*s)
    print("/".join(p.split("/")[-3:]),"around menu: %d"%d[halo].max()," strip under the bar: %d"%d[877*s:883*s,4*s:816*s].max())
