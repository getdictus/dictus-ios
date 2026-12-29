"""same.py BEFORE AFTER pad|phone : is each pill at the same place and size? Edge = brightest rim/luminance
boundary along the pill's two axes; also pixels inside the capsule (1 pt in) that changed by > 2."""
import sys,numpy as np
from PIL import Image
a,b=[np.asarray(Image.open(p).convert("RGB")).astype(float) for p in sys.argv[1:3]]; pad=sys.argv[3]=="pad"
s=2 if pad else 3; pw,ph=(72,46) if pad else (56,36); H,W,_=a.shape
def glyph(im):
    g=im[...,1]-np.maximum(im[...,0],im[...,2])>60; g[:H//3]=False; g[:,:W-110*s]=False
    y,x=np.nonzero(g); c=(abs(y-np.median(y))<ph*s*.3)&(abs(x-np.median(x))<pw*s*.3)
    return x[c].min(),x[c].max(),y[c].min(),y[c].max()
ga,gb=glyph(a),glyph(b); print("check glyph box px before/after:",[int(v) for v in ga],[int(v) for v in gb])
gx=(ga[0]+ga[1]+1)/2; gy=(ga[2]+ga[3]+1)/2; lx=(W-gx) if pad else (12+28)*s
Y,X=np.mgrid[0:H,0:W]
for n,cx in (("cross",lx),("check",gx)):
    d=np.hypot(np.maximum(abs(X+.5-cx)-(pw-ph)*s/2,0),Y+.5-gy)-ph*s/2
    df=abs(a-b).max(axis=2); m=d<-1*s
    print(n,"inside: px changed >2:",int((df[m]>2).sum()),"of",int(m.sum()),"max",df[m].max())
    for lab,im in (("before",a),("after",b)):
        L=im@[.299,.587,.114]; r=[]
        for line,o in ((L[int(gy)-2:int(gy)+2].mean(0),cx),(L[:,int(cx-9*s):int(cx-7*s)].mean(1),gy)):
            half=(pw if line.size==W else ph)*s/2
            for sg in(-1,1):
                c=int(o+sg*half); w=line[c-5:c+6]; r.append(c-5+int(abs(np.diff(w)).argmax()))
        print("  ",lab,"edges px L,R,T,B:",r)
