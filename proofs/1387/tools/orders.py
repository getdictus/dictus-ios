"""orders.py: builds orders.md from the .jsonl files; prints the counts and what breaks the two rules."""
import json, re, subprocess, collections
P="~/Library/Caches/k1387/from-tmp/m87/"; J=lambda f:[json.loads(l) for l in open(f)]
LN=dict(fr="French AZERTY",en="English QWERTY",es="Spanish QWERTY",de="German QWERTZ",deq="German QWERTY",esq="Spanish QWERTY without ñ")
TABLE=dict(fr="aeyuiocn",en="wertyuioasdghklzcn",es="euioasdlcn",de="euioasycn",deq="aou",esq="n")
# Menus read by eye on the capture: "lower / upper / third", selected in []. First round (no accessibility reading), and what the tree missed.
EYE={}
def eye(size,lang,ori,**k):
    for l,m in k.items(): EYE[size,lang,ori,l]=m
eye("mini","fr","portrait",a="ä æ à â á / ā å ã ª",e="ę ê é è ë / ē ė",u="ū ü û ù ú",i="į ì î ï í / ī",o="ó ö ô œ ò / ō ø õ º",c="č ç ć",n="ñ ń",y="ÿ")
eye("mini","es","portrait",a="ã ä á à â / ª æ ą å ā",e="ę ë é è ê / ē ė",i="į ì í ï î / ī",o="õ ö ó ò ô / ō œ ø º",u="ū ù ú ü û",c="č ç ć",s="š",n="ń")
eye("mini","de","portrait",a="ã â à á æ / ā å",e="ė ê é è ë",i="ì í î ï ī",o="œ ó ô ò õ / ō ø",u="ú û ù ū",c="č ç ć",n="ñ ń",s="ś š",y="ÿ")
eye("11","fr","portrait",a="ä æ à â á / ā å ã ª",e="ę ê é è ë / ē ė",o="ó ö ô œ ò / ō ø õ º",n="ñ ń",y="ÿ"); eye("11","es","portrait",l="l·l")
eye("13","fr","portrait",a="ã á â æ ä / ª ā å",e="ē ę ê ë ė",i="į ì î ï í / ī",o="ó ö ô œ ò / ō ø õ º",u="ú û ü ū",c="ć č",n="ñ ń",y="ÿ",s="")
eye("13","deq","portrait",a="æ á ä à â / ā ã å",o="õ ò ö ô ó / ō œ ø",u="ū ù ü û ú"); eye("13","esq","portrait",n="ñ ń")
eye("13","en","landscape",e="ě ê è é ë / ė ē ẽ ę",o="ǒ ô ò ó ö / ő õ ø œ ō")
eye("mini","en","uppercase",e="Ě Ê È É Ë / Ė Ē Ẽ Ę",r="Ř")
eye("mini","de","uppercase",e="Ė Ê É È Ë"); eye("11","en","landscape",o="ǒ ô ò ó ö / ő õ ø œ ō")
NOSEL={("13","deq"),("13","esq")}   # seen on the captures: menu open, nothing in blue
C=collections.OrderedDict(); back=[]
def add(size,lang,ori,l,typed,blue,ax=None,cap=False,fresh=False):
    k=(size,lang,ori,l); 
    if fresh or k not in C: C[k]=dict(typed=[],blue=None,menu=None,by="")
    c=C[k]; c["typed"]+=typed
    if blue: c["blue"]=blue
    if ax: c["menu"]=ax; c["by"]="tree + capture"
def split(t,n):
    if n and len(t)==3*n and t=="l·l"*n: return ["l·l"]*n
    return list(t) if len(t)==n else [t]
for r in J(P+"fr-mini.jsonl"):
    t=r["typed"]; l=r["key"]
    if l in TABLE["fr"]: add("mini","fr","uppercase" if t[0].isupper() else "portrait",l,t,r["blue"])
for r in J(P+"mini.jsonl"):
    if r["where"] in("es","de") and r["key"] in TABLE[r["where"]]: add("mini",r["where"],"portrait",r["key"],r["typed"],r["blue"])
for g,n,t in J(P+"single.jsonl"):
    if n.endswith(" lift"): add("mini",g,"portrait",n[0],t,None)
for s in("11","13"):
    for r in J(P+f"p{s}.jsonl"):
        if r["where"]!="side": add(s,"fr","portrait",r["key"],r["typed"],r["blue"])
for s in("mini","11","13"):
    for r in J(f"r2-{s}.jsonl"):
        w,l=r["where"],r["key"]
        if w.startswith("back"): back.append((s,l,r["move"],r["typed"])); continue
        lang,_,x=w.partition("-")
        if lang in("deqp","esqp") or x=="rest" or "typed" not in r: continue
        ori={"":"portrait","up":"uppercase","side":"landscape","more":"portrait"}[x]; t=split(r["typed"],r["lifts"]); m=None
        if r.get("ax"):
            if isinstance(r["ax"][0],str):  # first series: the tree's own order, top row first, five per row at most
                f=r["ax"]; n=len(f); low=f[-min(n,5):] if n!=4 else f; rest=f[:n-len(low)]; ups=[]
                while rest: ups.append(rest[-5:]); rest=rest[:-5]
                m=[low]+ups
            else:
                rows={}
                for q,x0,y0 in r["ax"]: rows.setdefault(round(y0/8),[]).append((x0,q))
                m=[[q for _,q in sorted(v)] for _,v in sorted(rows.items(),reverse=True)]
        add(s,lang,ori,l,t,r["blue"],m,fresh=x!="more" and (s,lang,ori,l) in C and x!="up")
for k,m in EYE.items():
    if k in C: C[k]["menu"]=[q.split() for q in m.split(" / ")] if m else []; C[k]["by"]="capture"
OWN={("mini","es"):"ñ",("11","es"):"ñ",("13","es"):"ñçº",("mini","de"):"äöüß",("11","de"):"äöüß",("13","de"):"äöüß",("13","fr"):"éèçàù"}
src=subprocess.run(["git","-C","~/.t3/worktrees/dictus/feature-1354-ipad-k4a-r-def8bd7e9d3c2fbd","show","origin/develop:DictusCore/Sources/DictusCore/Languages/LongPressAccents.swift"],capture_output=True,text=True).stdout
DICT={}
for n,g in(("french","fr"),("english","en"),("spanish","es"),("german","de")):
    b=src.split(f"static let {n}: ")[1].split("\n    ]")[0]; DICT[g]={m[0]:re.findall(r'"([^"]+)"',m[1]) for m in re.findall(r'"(.)": \[([^\]]*)\]',b)}
out=[]; bad=[]; own=[]; plan={}; short=[]
for s in("mini","11","13"):
    plan[s]=[(s,g,"portrait",l) for g in LN for l in TABLE[g]]+([(s,"fr","portrait","s")] if s=="13" else [])+[(s,g,"uppercase",l) for g,u in dict(fr="ey",en="er",es="es",de="ey").items() for l in u]+[(s,"en","landscape",l) for l in "eo"]
val=collections.Counter(); mea=collections.Counter(); miss=[]
for s in plan:
    for k in plan[s]:
        c=C.get(k)
        if not c or c["menu"] is None: miss.append(k); continue
        mea[s]+=1; t=c["typed"]; low=c["menu"][0] if c["menu"] else []; plain=k[3].upper() if k[2]=="uppercase" else k[3]
        nosel=(k[0],k[1]) in NOSEL; mid=low[(len(low)-1)//2] if len(low)>1 else None; sel=None if nosel or len(low)<2 else t[0]
        ok=len(t)>=3 and len(set(t))==1
        if ok: val[s]+=1
        else: short.append((k,t))
        if t[0]!=(mid or plain): bad.append((k,"middle",mid,"typed",t[0]))
        if mid and not nosel and not c["blue"]: short.append((k,"no blue seen"))
        if k[2]!="uppercase":
            i=[q for r in c["menu"] for q in r if q in OWN.get((k[0],k[1]),"")]
            if i: own.append((k,i))
        rows=[" ".join(f"**{q}**" if q==sel and n==0 else q for q in r) for n,r in enumerate(c["menu"])]
        out.append(f"| {s} | {LN[k[1]]} | {plain} | {k[2]} | {rows[0] if rows else 'no menu'} | {' // '.join(rows[1:]) or '–'} | {sel or 'none'} | {t[0] if len(set(t))==1 else ' '.join(t)} | {len(t)} | {c['by']} |")
json.dump([[*k,c["menu"],c["typed"]] for k,c in C.items()],open("orders.json","w"),ensure_ascii=False)
for s in plan: print(s,"planned",len(plan[s]),"measured",mea[s],"validated",val[s])
print("MISSING",miss); print("SHORT",short); print("MIDDLE",*bad,sep="\n "); print("OWN KEY",*own,sep="\n ")
diff=[]
for s in plan:
    for g in("fr","en","es","de"):
        for l in TABLE[g]:
            c=C.get((s,g,"portrait",l))
            if not c or c["menu"] is None: continue
            a={q for r in c["menu"] for q in r}; d=set(DICT[g][l]); 
            if d-a: diff.append((s,g,l,"Dictus only","".join(sorted(d-a))))
            if a-d: diff.append((s,g,l,"Apple only","".join(sorted(a-d))))
print("DIFF",*diff,sep="\n ")
for b in back: print("BACK",b)
open("orders.rows","w").write("\n".join(out)+"\n")
