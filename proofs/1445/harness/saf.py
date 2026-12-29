"""saf.py <udid> <x> <y> <outdir> <start> <n> <trace yes|no> label:dx:dy...
Safari's address bar, already open on a long invented address. The caret is placed by arrow keys, and read by
typing one letter with the hardware keyboard, comparing the field's text with the address, then deleting it: exact."""
import json,subprocess as sp,sys,time,re,os
u,x,y,out,start,n,trace=sys.argv[1:8]; x=float(x);y=float(y);start=int(start);os.makedirs(out,exist_ok=True)
url=open(os.path.dirname(os.path.abspath(__file__))+'/url.txt').read().strip()
def axe(*a): return sp.run(['axe',*map(str,a),'--udid',u],capture_output=True,text=True,check=True).stdout
def field():
    f=[]
    def w(o):
        if isinstance(o,list): [w(i) for i in o]
        elif isinstance(o,dict):
            if o.get('AXUniqueId')=='URL': f.append(o.get('AXValue'))
            [w(v) for v in o.values() if isinstance(v,(list,dict))]
    w(json.loads(axe('describe-ui'))); return f[0]
def pos():
    axe('key',29); time.sleep(.3); t=field()
    assert len(t)==len(url)+1,(len(t),t)
    p=next((i for i in range(len(url)) if t[i]!=url[i]),len(url)); assert t[:p]+t[p+1:]==url
    axe('key',42); time.sleep(.3); return p
def go(a,b):
    d=b-a
    while d:
        k=min(abs(d),90); axe('key-sequence','--keycodes',','.join(['79' if d>0 else '80']*k),'--delay','0.01'); d-=k if d>0 else -k
    time.sleep(.5)
def drag(dx,dy): axe('drag','--hold',.8,'--start-x',x,'--start-y',y,'--end-x',x+dx,'--end-y',y+dy,'--duration',.5,'--steps',30,'--post-delay',.05); time.sleep(.4)
log=None
if trace=='yes':
    log=open(out+'/trace.log','w'); p=sp.Popen(['xcrun','simctl','spawn',u,'log','stream','--level','debug','--predicate','subsystem == "com.pivi.dictus" AND category == "trackpad"'],stdout=log); time.sleep(1.5)
def moves(): return open(out+'/trace.log').read().count('trackpad move') if log else None
f=open(out+'/passes.txt','a')
def say(s): print(s,flush=True); f.write(s+'\n')
say(sp.run('uptime',capture_output=True,text=True).stdout.strip())
drag(-30,0); at=pos()
for g in sys.argv[8:]:
    l,dx,dy=g.split(':')
    for i in range(int(n)):
        go(at,start); b=pos(); m=moves(); drag(float(dx),float(dy)); time.sleep(.2); k=moves(); at=pos()
        say(f'{l} | before {b} | after {at} | length {len(url)} | moves={k-m if log else "-"} | pass {i+1}')
if log:
    p.terminate(); t=open(out+'/trace.log').read(); say(f"paces: apple={t.count('pace=apple')} hex={t.count('pace=hex')}")
