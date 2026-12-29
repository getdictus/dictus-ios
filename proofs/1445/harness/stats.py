import re,sys,glob,statistics as st
d=sys.argv[1]
def load(names):
    h=[];t=[]
    for n in names:
        for l in open(f'{d}/{n}.txt'):
            m=re.search(r'handler_us=([\d.]+) touch_ms=([\d.]+)',l)
            if m: h.append(float(m[1])); t.append(float(m[2]))
    return h,t
p=lambda v,q: sorted(v)[min(len(v)-1,int(q*len(v)))]
for name,ns in [('develop',sys.argv[2].split(',')),('fix',sys.argv[3].split(','))]:
    for g in [[n] for n in ns]+[ns]:
        h,t=load(g); print(f"{name:8} {'+'.join(g):18} n={len(h)} handler us: median {st.median(h):.0f} p95 {p(h,.95):.0f} | touch->cursor ms: median {st.median(t):.2f} p95 {p(t,.95):.2f}")
