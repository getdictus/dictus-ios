"""suites.py <run>: every read of each trial, in order, counted."""
import collections,sys
T=[];cur=None;ev=[];C=collections.OrderedDict()
for f in('runner','host'):
    for l in open(f'runs/{sys.argv[1]}/{f}.tsv'):
        p=l.rstrip('\n').split('\t')
        if len(p)==4: ev.append((float(p[0]),*p[1:]))
ev.sort(key=lambda e:e[0])
for e in ev:
    if e[2]=='trial': cur=(e[3].split('#')[0],[]);T.append(cur)
    elif cur and e[2]=='read': cur[1].append(e[3] or '(vide)')
for n,r in T: C.setdefault(n,collections.Counter())[' > '.join(r)]+=1
for n,c in C.items(): print(n,dict(c))
