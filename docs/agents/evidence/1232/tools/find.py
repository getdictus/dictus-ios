# find.py <label-substring>: centre of the last-listed smallest element whose label starts with it (axe describe-ui JSON on stdin).
import json, sys
want = sys.argv[1]; best = None
def walk(n):
    global best
    for e in (n if isinstance(n, list) else [n]):
        l = e.get('AXLabel') or ''; f = e.get('frame')
        if f and l.startswith(want):
            if best is None or f['width'] * f['height'] <= best['width'] * best['height']: best = f
        walk(e.get('children', []))
walk(json.load(sys.stdin))
if best: print(round(best['x'] + best['width'] / 2), round(best['y'] + best['height'] / 2))
