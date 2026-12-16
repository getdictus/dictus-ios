import csv, sys, unicodedata
def load(p):
    rows = {}
    with open(p) as f:
        r = csv.DictReader(f, delimiter='\t')
        seen = {}
        for x in r:
            k = (x['lang'], x['sentence'])
            i = seen.get(k, 0); seen[k] = i + 1
            rows[(x['lang'], int(x['sentence']), i)] = x
    return rows
a, b = load(sys.argv[1]), load(sys.argv[2])
langs = sorted({k[0] for k in a})
for lang in langs:
    keys = sorted(k for k in a if k[0] == lang)
    ok = lambda r: r['final'].lower() == r['intended'].lower()
    fa = sum(ok(a[k]) for k in keys); fb = sum(ok(b[k]) for k in keys)
    gains = [k for k in keys if not ok(a[k]) and ok(b[k])]
    losses = [k for k in keys if ok(a[k]) and not ok(b[k])]
    other = [k for k in keys if not ok(a[k]) and not ok(b[k]) and a[k]['final'] != b[k]['final']]
    print(f"## {lang}: words {len(keys)}, right {fa} -> {fb}, gains {len(gains)}, losses {len(losses)}, wrong->other wrong {len(other)}")
    def prev(k):
        p = a.get((k[0], k[1], k[2]-1)); return p['intended'] if p else '-'
    for tag, L in (('GAIN', gains), ('LOSS', losses), ('OTHER', other)):
        for k in L:
            print(f"{tag}\t{k[1]}\t{prev(k)} {a[k]['intended']}\ttyped={a[k]['typed']}\tbase={a[k]['final']}\thead={b[k]['final']}")
