"""mic.py IMG... : is iOS's dictation microphone drawn under the keyboard (iPhone 17, box 340-372 x 815-852 pt)? The globe is the control."""
import sys,numpy as np
from PIL import Image
for p in sys.argv[1:]:
    L=np.asarray(Image.open(p).convert("L")).astype(int)
    n=lambda x0,x1:int((abs(L[815*3:852*3,x0*3:x1*3]-np.median(L[815*3:852*3,200*3:260*3]))>60).sum())
    a=np.asarray(Image.open(p).convert("RGB")).astype(int)[540*3:578*3,330*3:384*3]; d=(a[...,2]-a[...,0]>120).sum()>4000 or ((a[...,1]-np.maximum(a[...,0],a[...,2])>60).sum()>400)
    m,g=n(340,372),n(26,58); print(f"{'Dictus' if d else 'NOT DICTUS':10s} {p.split('/')[-1]:44s} microphone {'PRESENT' if m>300 else 'absent':8s} ({m} px)  globe {'present' if g>300 else 'ABSENT'} ({g} px)")
