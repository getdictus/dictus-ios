"""lost.py : for each fast20 pass, the letters sent, received by the keyboard (touch trace) and written; where each missing one was lost."""
import json, sys, difflib, collections
rows = [json.loads(l) for l in open("fast20.jsonl")]
def received(r):
    """Letters of the touches that landed, from the trace; the trace is in the grid's own coordinates, 827.5 pt below the screen's top."""
    out = []
    for l in r["raw"]:
        a = l.split()
        if a[1] != "touchesBegan": continue
        for q in a[3:]:
            x, y = map(float, q.split("@")[1].split(",")); k, d = min(((k, (g[0]-x)**2 + (g[1]-827.5-y)**2) for k, g in r["grid"].items() if k != " "), key=lambda v: v[1])
            sp = r["grid"][" "]; out.append((" " if abs(sp[1]-827.5-y) < 30 else k, float(a[0])))
    return out
def missing(a, b):
    r = []
    for op, i, j, m, n in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if op != "equal": r.append((op, i, a[i:j], b[m:n]))
    return r
tot = collections.defaultdict(lambda: [0, 0, 0, 0, 0, 0])
for r in rows:
    R = received(r); rec = "".join(k for k, _ in R); w = r["want"]; T = tot[(r["tag"], r["after_restart"])]
    T[0] += 1; T[1] += r["typed"] == w; T[2] += len(w); T[3] += len(rec); T[4] += len(r["typed"]); T[5] += rec != r["typed"]
    ups = r["ended"] + r["cancelled"]; at = [t for _, t in R]; gap = max((b-a for a, b in zip(at, at[1:])), default=0)
    print(r["session"], r["tag"], "RESTART" if r["after_restart"] else "       ", "load", r["load"], "sent", len(w), "received", len(rec), "written", len(r["typed"]), "exact" if r["typed"] == w else "MISS", f"menu {r['menu_open']} span {at[-1]-at[0]:.2f}s longest gap {gap*1000:.0f} ms", "" if r["typed"] == w else f"\n      written  {r['typed']!r}\n      received {rec!r}\n      sent->received {missing(w, rec)}\n      received->written {missing(rec, r['typed'])}  log mirror {r['mirror'][len(r['mirror'])-len(r['typed']):]!r}")
for k in sorted(tot): print(k, dict(zip(("passes", "exact", "sent", "received", "written", "passes where written differs from received"), tot[k])))
