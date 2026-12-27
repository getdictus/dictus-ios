"""fdiff.py <dir> : develop against the PR while recording, inside the floating panel, split at the ✓ and its ring."""
import subprocess,sys
D=sys.argv[1]; W,H=1640,2360
l=lambda f:subprocess.check_output(['magick',f'{D}/{f}.png','-alpha','off','-depth','8','rgb:-'])
a,b=l('before-recording'),l('after-recording')
inn=out=0; mx=0; pts=[]
for y in range(1131,1985):
    if a[3*(y*W+498):3*(y*W+1164)]==b[3*(y*W+498):3*(y*W+1164)]: continue
    for x in range(498,1164):
        i=3*(y*W+x)
        if a[i:i+3]!=b[i:i+3]:
            d=max(abs(p-q) for p,q in zip(a[i:i+3],b[i:i+3]))
            if 985<=x<=1133 and 1129<=y<=1239: inn+=1
            else: out+=1; mx=max(mx,d); pts.append((x,y))
print(f'recording, develop against the PR, inside the panel: {inn} px differ on ✓ and its ring; {out} px elsewhere, by at most {mx} of 255', f'(x {min(p[0] for p in pts)}-{max(p[0] for p in pts)}, y {min(p[1] for p in pts)}-{max(p[1] for p in pts)})' if pts else '')
