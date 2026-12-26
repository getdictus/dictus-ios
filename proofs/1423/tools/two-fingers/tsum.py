import json, sys
size=sys.argv[1]
for tag in sys.argv[2:]:
    print("==",size,tag)
    for l in open(f"duo-{tag}.jsonl"):
        r=json.loads(l)
        if r["size"]!=size or r["gesture"].startswith("fast"): continue
        T=r["trace"]; f=lambda k:[h[k] for h in T]
        print(f'{r["gesture"]:13}',r["typed"],"menu",f("menu"),"B",f("b"),{str(x)[5:] for x in f("b_menu")},"Bup",f("b_up"),"Aup",f("a_up"),"holds",[len(h["holds"]) for h in T])
