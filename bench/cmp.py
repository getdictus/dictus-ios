# cmp.py base cand...: outcome counts and every word whose outcome changed
import csv,sys,glob,os,collections,difflib
D=os.path.dirname(os.path.abspath(__file__))+"/out/"
n=lambda s:s.lower().replace("’","'")
def rows(l):
    r=[]
    for d in ("mono","tato1","tato2","tato3","tato4","bil","fr","learned"):
        p=f"{D}{l}/{d}/commits.tsv"
        if not os.path.exists(p): continue
        g="tato" if d[:4]=="tato" else "mono" if d=="learned" else d
        for x in csv.DictReader(open(p,encoding="utf-8"),delimiter="\t",quoting=csv.QUOTE_NONE):
            r.append(((g,x["lang"] if g!="tato" else "tatoeba",d+x["sentence"]),n(x["intended"]),n(x["typed"]),n(x["final"])))
    for x in csv.DictReader(open(f"{D}{l}/pair/pair.tsv",encoding="utf-8"),delimiter="\t",quoting=csv.QUOTE_NONE):
        if x["policy"]=="check": r.append((("pair",x["run"],x["sentence"]),n(x["meant"]),n(x["typed"]),n(x["final"])))
    return r
def oc(m,t,f): return "kept" if t==m==f else "broken" if t==m else "fixed" if f==m else "missed" if f==t else "miscorr"
a=rows(sys.argv[1]);v="-v" in sys.argv
for l in [x for x in sys.argv[2:] if x!="-v"]:
    b=rows(l); T=collections.defaultdict(lambda:[collections.Counter(),collections.Counter()]); ch=[]
    A=collections.OrderedDict();B=collections.OrderedDict()
    for x in a: A.setdefault(x[0],[]).append(x[1:])
    for x in b: B.setdefault(x[0],[]).append(x[1:])
    g=lambda q:q in("kept","fixed")
    for k in A:
        if k not in B: miss=1; continue
        for i,W in((0,A[k]),(1,B[k])):
            for q in W:
                for kk in ((k[0],k[1]),(k[0],"ALL")): T[kk][i][oc(*q)]+=1
        sm=difflib.SequenceMatcher(a=A[k],b=B[k],autojunk=False)
        for t,i1,i2,j1,j2 in sm.get_opcodes():
            if t=="equal": continue
            P,Q=A[k][i1:i2],B[k][j1:j2]
            bo=sum(not g(oc(*q)) for q in P); bn=sum(not g(oc(*q)) for q in Q)
            ch.append(("WORSE" if bn>bo else "BETTER" if bn<bo else "same",)+k+(" ".join(q[0] for q in P)," ".join(q[1] for q in P)," ".join(q[2] for q in P)," ".join(q[2] for q in Q)))
    print("##",l)
    for k in sorted(T):
        if v or k[1]=="ALL": print("  %-5s %-14s"%k," ".join(f"{o}={T[k][0][o]}->{T[k][1][o]}" for o in("kept","fixed","broken","missed","miscorr")))
    c=collections.Counter((x[0],x[1]) for x in ch); print("  ",dict(c))
    if v:
        for x in sorted(ch): print("  ","|".join(x))
