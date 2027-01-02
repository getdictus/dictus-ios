"""compte_coincee.py <run>...: per pair and delay, what the field holds before and after the next touch."""
import sys,collections
for run in sys.argv[1:]:
    ids=[];ev=[];cur=None;T=[]
    for f in('runner','host'):
        for l in open(f'runs/{run}/{f}.tsv'):
            p=l.rstrip('\n').split('\t')
            if len(p)==4: ev.append((float(p[0]),*p[1:]))
    ev.sort(key=lambda e:e[0])
    for e in ev:
        if e[2]=='trial': cur=[e[3]];T.append((cur,[],[]))
        elif cur is not None and e[2]=='read': T[-1][1].append(e[3])
        elif cur is not None and e[2]=='sent': T[-1][2].append(e[3])
    C=collections.OrderedDict(); G=collections.defaultdict(list)
    for (i,),r,s in T:
        n=i.split('#')[0]
        if n=='warm' or len(r)<2: continue
        p=n.split('-')[0]; a,b=r[0].lower(),r[-1].lower()
        k='ok' if a==p and b==p+'o' else 'en attente' if a==p[0] and b==p+'o' else 'perdue' if b in(p[0]+'o',p[1]+'o','o') else 'doublée' if len(b)>3 else 'autre:'+a+'>'+b
        C.setdefault(n,collections.Counter())[k]+=1
        q=s[0].split(); D=sorted(float(x.split('D')[0]) for x in q[1:] if 'D' in x); G[n].append(D[1]-D[0])
    print('##',run); 
    for n in sorted(C): print(f"{n} | essais {sum(C[n].values())} | {dict(C[n])} | écart réel {min(G[n]):.0f}..{max(G[n]):.0f} ms")
