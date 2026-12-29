import re,collections,itertools
N='./'  # run from this folder
def load(d):
    r=collections.OrderedDict(); c=collections.Counter()
    for l in open(N+d+'/passes.txt'):
        m=re.match(r'(.+?) \| (\S+) -> (\S+) \| (valid|REPLAY valid|REJECTED|REPLAY)(.*?)\|',l)
        if m:
            c['valid' if 'valid' in m[4] else 'rejected']+=1
            r.setdefault(m[1],[[],[]])[0 if 'valid' in m[4] else 1].append(m[3])
    return r,c
def cell(v):
    if not v: return ''
    a,b=v; s=a[0] if len(set(a))==1 else ', '.join(a)
    return s
NAMES={'back-quick':'60 along with 15 down, then 30 back with 7.5 down, quick','rest-slant':'40 along, 0.4 s rest, 60 along with 30 down (30 samples), from 3:20','back-short':'52 along with 20.28 down, then 3 back with 1.17 down, quick','rest-slant-3':'40 along, 0.4 s rest, 60 along with 30 down in 3 samples, from 3:20','drift-rest-small':'52 along with 20.28 down, 0.4 s rest, 5 along with 3 down','height-rest':'11 down, 1 up eleven times, 0.4 s rest, 15 along with 8 down'}
tot={}
for title,cols in (('iPad mini',['ipad-apple','ipad-develop-off','ipad-dictus-off','ipad-develop-on','ipad-dictus-on']),('iPhone 17',['iphone-apple','iphone-develop-off','iphone-fix-off','iphone-develop-on','iphone-fix-on'])):
    D={c:load(c) for c in cols}; print('**'+title+'**\n\n| Drag | Apple | Before, off | After, off | Before, on | After, on |\n|---|---|---|---|---|---|')
    for g in D[cols[2]][0]: print('| '+NAMES.get(g,g)+' | '+' | '.join(cell(D[c][0].get(g)) for c in cols)+' |')
    print(); tot.update({c:D[c][1] for c in cols})
for c in tot: print('-',c,dict(tot[c]))
print('sum new',sum(v['valid'] for c,v in tot.items() if 'ipad-develop' not in c),sum(v['rejected'] for c,v in tot.items() if 'ipad-develop' not in c))
print('rejected with a line differing from the valid ones:')
for c in tot:
    for g,(a,b) in load(c)[0].items():
        for x in b:
            if x[0] not in {y[0] for y in a}: print(c,g,x,a)
