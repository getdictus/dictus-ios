import json, sys
rows = [json.loads(l) for l in open(sys.argv[1])]
for d in rows:
    if d['op'] in ('after', 'tap') or 'error' in d:
        r = d.get('readout') or d.get('error')
        print(f"  {d.get('name'):22} {r}")
