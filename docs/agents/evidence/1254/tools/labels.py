import json,sys
pat=sys.argv[2] if len(sys.argv)>2 else ''
def walk(n):
    if isinstance(n,list):
        for x in n: walk(x)
        return
    l=n.get('AXLabel') or ''
    f=n.get('frame') or {}
    if pat.lower() in l.lower() and l: print(repr(l), n.get('type'), round(f.get('x',0)+f.get('width',0)/2), round(f.get('y',0)+f.get('height',0)/2), n.get('AXUniqueId'), n.get('AXValue'))
    for c in n.get('children',[]) or []: walk(c)
walk(json.load(open(sys.argv[1])))
