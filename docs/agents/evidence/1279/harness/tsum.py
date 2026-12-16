import re,sys
g=[];cur=[]
for l in open(sys.argv[1]):
    m=re.search(r'trackpad (move|lift|event) (.*)',l)
    if not m: continue
    if m.group(1)=='lift':
        g.append((cur,m.group(2))); cur=[]
    elif m.group(1)=='move':
        d=dict(kv.split('=') for kv in m.group(2).split())
        cur.append({k:float(v) for k,v in d.items()})
for i,(mv,lift) in enumerate(g):
    if not mv: print(i,'(no moves)',lift); continue
    dx=sum(x['dx'] for x in mv); dy=sum(x['dy'] for x in mv)
    eff=sum((x['dx']**2+x['dy']**2)**.5*x['gain'] for x in mv)
    raw=sum((x['dx']**2+x['dy']**2)**.5 for x in mv)
    t0=mv[0]['t']; t1=mv[-1]['t']
    off=sum(x['offset'] for x in mv)
    print(f"{i:2} n={len(mv):3} dx={dx:6.1f} dy={dy:6.1f} dur={t1-t0:6.1f}ms first(dt={mv[0]['dt']:.0f} d={(mv[0]['dx']**2+mv[0]['dy']**2)**.5:.1f} g={mv[0]['gain']:.2f}) meanGain={eff/raw if raw else 0:.2f} maxSpeed={max(x['speed'] for x in mv):.0f} offset={off:.0f} {lift}")
    if len(sys.argv)>2 and str(i) in sys.argv[2].split(','):
        for x in mv: print('    ',x)
