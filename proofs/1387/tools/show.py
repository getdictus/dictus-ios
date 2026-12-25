import json,sys
for r in list(map(json.loads,open(f"r2-{sys.argv[1]}.jsonl")))[int(sys.argv[2]) if len(sys.argv)>2 else 0:]:
    rows={}
    for q in r.get("ax") or []:
        if isinstance(q,list): rows.setdefault(round(q[2]),[]).append(q[0])
    print(r["where"],r["key"],r.get("typed"),"blue" if r.get("blue") else "-"," / ".join(" ".join(v) for k,v in sorted(rows.items(),reverse=True)),r.get("move") or "",(r.get("mode") or r.get("note") or "")[6:28])
