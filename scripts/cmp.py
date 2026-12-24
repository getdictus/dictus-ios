# cmp.py base cand...: outcome counts and every word whose outcome changed
# WORSE: a right result became wrong, or a typo left as typed became a wrong word.
# BETTER: the reverse. OTHER-WRONG: a wrong word before, another wrong word now.
# Words changed together (a missed space) are one case, left as typed only if all of them were.
import csv,sys,glob,os,collections,difflib
D=os.path.dirname(os.path.abspath(__file__))+"/out/"
n=lambda s:s.lower().replace("’","'")
def rows(l):
    r=[]
    for d in ("mono","learned","bil","fr","tatoq1","tatoq2","tatoq3","tatoq4","monoaz","tatoaz"):
        p=f"{D}{l}/{d}/commits.tsv"
        if not os.path.exists(p): continue
        g="tatoq" if d[:5]=="tatoq" else "mono" if d=="learned" else d
        for x in csv.DictReader(open(p,encoding="utf-8"),delimiter="\t",quoting=csv.QUOTE_NONE):
            r.append(((g,x["lang"],d+x["sentence"]),n(x["intended"]),n(x["typed"]),n(x["final"])))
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
    left=lambda W:all(oc(*q)=="missed" for q in W)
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
            ch.append(("WORSE" if bn>bo or bn==bo and left(P) and not left(Q) else "BETTER" if bn<bo or left(Q) and not left(P) else "OTHER-WRONG",)+k+(" ".join(q[0] for q in P)," ".join(q[1] for q in P)," ".join(q[2] for q in P)," ".join(q[2] for q in Q)))
    print("##",l)
    for k in sorted(T):
        if v or k[1]=="ALL": print("  %-5s %-14s"%k," ".join(f"{o}={T[k][0][o]}->{T[k][1][o]}" for o in("kept","fixed","broken","missed","miscorr")))
    c=collections.Counter((x[0],x[1]) for x in ch); print("  ",dict(c))
    for o in("WORSE","BETTER","OTHER-WRONG"): print(f"   {o}: {sum(x[0]==o for x in ch)} cases, {len({x[5] for x in ch if x[0]==o})} different typed words")
    if v:
        for x in sorted(ch,key=lambda x:(("WORSE","BETTER","OTHER-WRONG").index(x[0]),x)): print("  ","|".join(x))
