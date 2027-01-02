"""plan_controles.py: plans/controles.txt (next key right after n+j, slides, overlapping thumbs, accents) and plans/glisse.txt (swiped words)."""
K={k:(24.5+39.45*i,612.3) for i,k in enumerate("azertyuiop")}; K.update({k:(24.5+39.45*i,666.3) for i,k in enumerate("qsdfghjklm")})
K.update({"w":(83,720.8),"x":(122.5,720.8),"c":(162,720.8),"v":(201.5,720.8),"b":(241,720.8),"n":(280,720.8),"space":(217,774.5),"delete":(371,720.8),"send":(345,300)})
t=lambda k,a,b,dx=0: f"{K[k][0]+dx:.1f},{K[k][1]:.1f},{a},{b}"
L=["warm\tcmd:show wait:2500 cmd:read wait:200"]
def add(n,i,touch,rest="wait:400 cmd:read wait:60"): L.append(f"{n}#{i}\tcmd:empty wait:400 touch:{touch} {rest}")
o=f"touch:{t('o',0,45)} wait:300 cmd:read wait:60"
for i in range(5):
    # n then j 80 ms later, then the next tap 125 ms after j's lift (250 ms after n)
    for k in("space","delete","send"): add("suite-"+k,i,f"{t('n',0,45)};{t('j',80,125)};{t(k,250,300)}",f"wait:500 cmd:read wait:40 {o}")
for i in range(10):
    add("glissement-e-r",i,f"{t('e',0,400)},{K['r'][0]},{K['r'][1]},250")
    add("glissement-n-j",i,f"{t('n',0,400)},{K['j'][0]},{K['j'][1]},250")
    add("pouces-e-o",i,f"{t('e',0,130)};{t('o',70,200)}")
    add("pouces-n-j",i,f"{t('n',0,130)};{t('j',70,200)}")
    add("pouces-n-j-e",i,f"{t('n',0,130)};{t('j',70,200)};{t('e',150,260)}")
for i in range(5):
    add("accent-e-sans-bouger",i,t("e",0,1200),"wait:600 cmd:read wait:60")
    for s in(1,2): add(f"accent-e-cran-{s}",i,f"{t('e',0,1500)},{K['e'][0]},{K['e'][1]},900,{K['e'][0]+39.45*s:.1f},{K['e'][1]},1200","wait:600 cmd:read wait:60")
open("plans/controles.txt","w").write("\n".join(L)+"\n")
def word(w,ms):
    p=[K[c] for c in w]; import math
    d=[0]; 
    for a,b in zip(p,p[1:]): d.append(d[-1]+math.dist(a,b))
    q=",".join(f"{x:.1f},{y:.1f},{ms*s/d[-1]:.0f}" for (x,y),s in zip(p[1:],d[1:]))
    return f"{p[0][0]:.1f},{p[0][1]:.1f},0,{ms+40},{q}"
L=["warm\tcmd:show wait:2500 cmd:read wait:200"]
for i in range(5):
    for w,ms in(("merci",900),("bonjour",1200)): add("swipe-"+w,i,word(w,ms),"wait:900 cmd:read wait:60")
open("plans/glisse.txt","w").write("\n".join(L)+"\n")
for n,k in(("cap-j","j"),("cap-n-accents","n"),("cap-e-accents","e")): open(f"plans/{n}.txt","w").write(f"{n}\tcmd:show wait:1500 cmd:empty wait:400 touch:{t(k,0,4000)} wait:200\n")
