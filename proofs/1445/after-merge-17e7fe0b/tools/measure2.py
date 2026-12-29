"""measure.py <udid> <x> <y> <outdir> <dictus|apple> <all|phone|reviews>: three valid passes of each gesture, five-line field.
A Dictus pass is valid when the keyboard's trace shows: the trackpad started, the finger's whole travel was delivered
(within 2 pt, before and after a rest), no gap over 50 ms between two moves (it would be a rest) and, for a gesture with a rest, one gap of 0.4 s
or more. Rejected passes are written with the reason and played again (8 tries at most). Apple's keyboard has no trace:
a pass is valid when the caret moved and no text was typed.
measure2: takes one more argument, what the PR description leads to expect (EXPECT below). A pass whose line differs, rejected or not, or that types text, is
never dropped: the gesture is played once more, then everything stops (exit 4). Stops too (exit 9) under 30 GiB free."""
import subprocess as sp,sys,time,os,re
u,x,y,out,kb,what=sys.argv[1:7]; exp=sys.argv[7]; x=float(x);y=float(y); os.makedirs(out,exist_ok=True)
H=os.path.dirname(os.path.abspath(__file__)); env=dict(os.environ,AXE_HID_STABILIZATION_MS='0',PATH=os.path.expanduser('~/.local/bin')+':'+os.environ['PATH'])
DRAGS={'60 left, 30 down':(-60,30),'60 right, 30 down':(60,30),'30 straight down':(0,30),'30 straight up':(0,-30),'60 left':(-60,0),'60 right':(60,0),'60 left, 30 up':(-60,-30),'80 left, 8 down':(-80,8),'80 left, 12 down':(-80,12),'80 left, 20 down':(-80,20)}
PHONE=['60 left, 30 down','30 straight down','60 left','80 left, 12 down']
# review gesture: start offset, total travel, travel after the rest (0: no rest)
REV={'back-quick':(69,(-30,22.5),0),'rest-slant':(76,(-100,30),(-60,30)),'back-short':(69,(-49,21.45),0),'rest-slant-3':(76,(-100,30),(-60,30)),'drift-rest-small':(69,(-57,23.28),(-5,3)),'height-rest':(69,(-15,8),(-15,8))}
names=PHONE if what=='phone' else list(REV) if what=='reviews' else list(DRAGS)+list(REV)
C=sp.run(['xcrun','simctl','get_app_container',u,'local.trackpadhost','data'],capture_output=True,text=True,check=True).stdout.strip()+'/Documents'
carets=lambda:open(C+'/carets.log').read().splitlines()
T=out+'/trace.log'; f=open(out+'/passes.txt','a')
log=sp.Popen(['xcrun','simctl','spawn',u,'log','stream','--level','debug','--predicate','subsystem == "com.pivi.dictus" AND category == "trackpad"'],stdout=open(T,'w'),stderr=sp.DEVNULL); time.sleep(2)
def say(s): print(s,flush=True); f.write(s+'\n'); f.flush()
def trace(): return [l for l in open(T,errors='replace').read().splitlines() if 'trackpad move' in l]
say(sp.run('uptime',capture_output=True,text=True).stdout.strip())
def play(name):
    start,total,rest=REV.get(name,(69,DRAGS.get(name),0))
    open(C+'/cmd','w').write(str(start)); time.sleep(.45); n=len(carets()); before=carets()[-1].split(); m=len(trace())
    if name in REV:
        steps=sp.run([sys.executable,H+'/gest.py',str(x),str(y),name],capture_output=True,text=True,check=True).stdout; open(f'{out}/{name}.steps','w').write(steps)
        r=sp.run(['axe','batch','--udid',u,'--stdin'],input=steps,env=env,capture_output=True,text=True)
    else: r=sp.run(['axe','drag','--hold','.8','--start-x',str(x),'--start-y',str(y),'--end-x',str(x+total[0]),'--end-y',str(y+total[1]),'--duration','.5','--steps','30','--post-delay','.05','--udid',u],env=env,capture_output=True,text=True)
    time.sleep(.55); c=carets(); after=c[-1].split(); path=[l.split()[2].split('+')[0] for l in c[n:]]; why=[]
    if r.returncode: why.append('axe failed: '+r.stderr[:80])
    if before[2]!=f'{start}+0': why.append('caret not placed')
    if any('TEXT-CHANGED' in l for l in c[n:]): why.append('text typed')
    info=''
    if kb=='dictus':
        v=[tuple(float(re.search(k+r'=(-?[\d.]+)',l)[1]) for k in (' dt',' dx',' dy')) for l in trace()[m:]]
        g=[a[0] for a in v[1:]]; sx=sum(a[1] for a in v); sy=sum(a[2] for a in v); big=[a for a in g if a>50]
        info=f'moves={len(v)} travel={sx:.1f},{sy:.1f} gaps>50ms={[round(a) for a in big]} pace={"/".join(sorted(set(re.search("pace=([a-z]+)",l)[1] for l in trace()[m:])))}'
        if not v: why.append('trackpad did not start')
        elif abs(sx-total[0])>2 or abs(sy-total[1])>2: why.append('travel not fully delivered')
        elif len(big)!=bool(rest) or (rest and big[0]<400): why.append('wrong rests')
        elif rest:
            k=[i for i,a in enumerate(v) if i and a[0]>50][0]
            if abs(sum(a[1] for a in v[k:])-rest[0])>2 or abs(sum(a[2] for a in v[k:])-rest[1])>2: why.append('travel after the rest is not the gesture')
    elif not path: why.append('caret did not move')
    d=lambda l:l[3][5:]+':'+l[4][4:]
    return d(before),d(after),why,info,' '.join(path)
S3={'back-quick':3,'back-short':3,'drift-rest-small':3,'height-rest':3}
E=[4,4,4,2,3,3,1,3,3,3]; FIX=dict(zip(DRAGS,E),**S3,**{'rest-slant':4,'rest-slant-3':4})
EXPECT={'fix-off':dict(FIX,**{'rest-slant-3':(4,5)}),'fix-on':dict(FIX,**{'60 left, 30 up':2}),'apple':dict(zip(DRAGS,[4,4,4,2,3,3,1,3,4,4])),
 'phone-fix':FIX,'phone-develop':dict(FIX,**{'60 left, 30 down':3}),'phone-apple':{}}[exp]
play('60 left'); say('(one warm-up drag, not counted)')
if len(sys.argv)>8: names=names[names.index(sys.argv[8]):] # resume at this gesture
for name in names:
    ok=0
    for i in range(8):
        b,a,why,info,path=play(name); ok+=not why
        say(f'{name} | {b} -> {a} | '+('valid %d'%ok if not why else 'REJECTED: '+', '.join(why))+f' | {info} | {path}')
        if ok==1 and not why: # where the caret ended, on screen
            q=f"{out}/{name.replace(', ','-').replace(' ','-')}.png"; sp.run(['xcrun','simctl','io',u,'screenshot',q],capture_output=True); sp.run(['sips','-Z','700',q],capture_output=True)
        bad='text typed' in why or (not {'trackpad did not start','caret not placed','caret did not move'}&set(why) and name in EXPECT and int(a.split(':')[0]) not in (EXPECT[name] if isinstance(EXPECT[name],tuple) else (EXPECT[name],)))
        if bad:
            tr=trace()[-40:]; say(f'CONTRADICTION {name}: expected line {EXPECT.get(name)}, got {a} {why}'); b,a,why,info,path=play(name)
            say(f'{name} | {b} -> {a} | REPLAY {"valid" if not why else ", ".join(why)} | {info} | {path}'); print('\n'.join(tr)); log.terminate(); sys.exit(4)
        s_=os.statvfs('/System/Volumes/Data')
        if s_.f_bavail*s_.f_frsize<30*2**30: say('STOP: under 30 GiB'); log.terminate(); sys.exit(9)
        if ok==3: break
    if ok<3: say(f'INCOMPLETE {name}: {ok} valid passes in 8')
log.terminate()
