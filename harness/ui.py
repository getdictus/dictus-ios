import json,sys
keys=[k.lower() for k in sys.argv[1:]]
def w(n):
    l=(n.get('AXLabel') or '')+' #'+str(n.get('AXUniqueId'))+' ='+str(n.get('AXValue'))
    if not keys or any(k in l.lower() for k in keys): print(l,n.get('AXFrame'),n.get('type'))
    for c in n.get('children',[]): w(c)
d=json.load(sys.stdin)
for x in (d if isinstance(d,list) else [d]): w(x)
