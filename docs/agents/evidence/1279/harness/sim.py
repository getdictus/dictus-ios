import re,sys,bisect
xs=[0,12,21,31,39,43,52,67,76,80,84,88,98,107,117,121,126,135,144,149,159,168,178,182,192,196,205,214,218,222,231,241,251,260,270,274,284,293,303,307,311,320,324,334,340,349,364,367,377,383,392,396]
g=[];cur=[]
for l in open(sys.argv[1]):
    m=re.search(r'trackpad (move|lift) (.*)',l)
    if not m: continue
    if m.group(1)=='lift': g.append(cur); cur=[]
    else:
        d={k:float(v) for k,v in (kv.split('=') for kv in m.group(2).split()) if k!='pace'}; cur.append(d)
speeds=g[:4]
def interp(table,s):
    if s<=table[0][0]: return table[0][1]
    for (a,ga),(b,gb) in zip(table,table[1:]):
        if s<=b: return ga+(gb-ga)*(s-a)/(b-a)
    a,ga=table[-2];b,gb=table[-1]
    return min(4,gb+(gb-ga)*(s-b)/(b-a))
def run(mv,table,rest=0.05,frame=1/60,window=0.03,minseg=1):
    path=[(0.0,0.0)]  # (t, x)
    t=0; x=0; travel=0
    for i,m in enumerate(mv):
        dt=m['dt']/1000; nt=(path[-1][0]+dt) if i>0 else 0.7
        if i==0: path=[(nt-dt,0.0)]
        nx=path[-1][1]+m['dx']
        if dt<=0:
            continue
        path.append((nt,nx)); path=path[-8:]
        # speed
        last=path[-1]; first=len(path)-2
        while first>0 and last[0]-path[first-1][0]<=window: first-=1
        first=min(first,max(0,len(path)-1-minseg))
        dist=0;dur=0
        for j in range(first+1,len(path)):
            seg=path[j][0]-path[j-1][0]
            dist+=abs(path[j][1]-path[j-1][1]); dur+=frame if seg>rest else seg
        s=dist/max(dur,1/120)
        travel+=m['dx']*interp(table,s)
    c=min(range(len(xs)),key=lambda k:abs(xs[k]-travel))
    return travel,c
hex_=[(40,1),(1000,2),(2690,3),(3690,4)]
apple=[(150,1.22),(400,1.86),(1000,2.67),(2000,3.37)]
for name,table,kw in [('hex',hex_,dict(rest=99)),('hex+rest',hex_,{}),
   ('T1+rest',[(60,1),(170,1.2),(450,1.9),(1100,2.7),(2100,3.4),(3000,4)],{}),
   ('T1+rest+2seg',[(60,1),(170,1.2),(450,1.9),(1100,2.7),(2100,3.4),(3000,4)],dict(minseg=2)),
   ]:
    r=[run(mv,table,**kw) for mv in speeds]
    print(f"{name:14}", ' '.join(f"+{c:2d}({t:5.1f}pt g={t/80:.2f})" for t,c in r))
print('apple         ', ' '.join(f"+{c}" for c in (12,19,27,34)), ' study 12/20/27/34')
for name,table in [('T2',[(60,1),(170,1.22),(450,1.95),(1100,2.8),(2100,3.5),(2700,4)]),
                   ('T3',[(60,1),(160,1.22),(400,1.9),(1000,2.75),(2000,3.45),(2800,4)])]:
    r=[run(mv,table) for mv in speeds]
    print(f"{name:14}", ' '.join(f"+{c:2d}({t:5.1f}pt g={t/80:.2f})" for t,c in r))
    for s in (40,83,100,150,400,1000,2000,3000): print('   ',s,round(interp(table,s),3))
