"""slow.py <udid> <x> <y> <outdir> <sleep s> <rounds>: 52 pt left with 20.28 down in 4 moves, 3 pt back with 1.17 down, slowly.
The fix build only, installed again each round: the switch off then on, <rounds> valid passes. Every pass is written. A pass is spoiled,
and played again, when it does not start at 3:13, or the keyboard did not get 5 moves at the expected pace, or a gap after the hold is under
30 or over 100 ms. A line other than 3 is never replayed: it stops everything (exit 3). Load average on each line. What the
keyboard received (dx, dy, ms since the move before; the first is the hold)."""
import subprocess as sp,sys,time,os,re
u,x,y,out,gap,n=sys.argv[1:7]; x=float(x);y=float(y); H=os.path.dirname(os.path.abspath(__file__)); os.makedirs(out,exist_ok=True)
env=dict(os.environ,AXE_HID_STABILIZATION_MS='0',PATH=os.path.expanduser('~/.local/bin')+':'+os.environ['PATH'])
r=lambda *a:sp.run(a,capture_output=True,text=True,env=env)
P=[(-13*i,5.07*i) for i in range(1,5)]+[(-49,21.45)]
steps=f'touch -x {x} -y {y} --down\nsleep 0.8\n'+f'\nsleep {gap}\n'.join(f'touch -x {x+a:.3f} -y {y+b:.3f} --down' for a,b in P)+f'\nsleep 0.05\ntouch -x {x+P[-1][0]:.3f} -y {y+P[-1][1]:.3f} --up\n'
open(out+'/gesture.steps','w').write(steps); f=open(out+'/passes.txt','a')
def say(s): print(s,flush=True); f.write(s+'\n'); f.flush()
C=r('xcrun','simctl','get_app_container',u,'local.trackpadhost','data').stdout.strip()+'/Documents'; carets=lambda:open(C+'/carets.log').read().splitlines()
def drag(s): r('axe','batch','--udid',u,*sum([['--step',l] for l in s.strip().split('\n')],[]))
B=os.path.dirname(H)+'/builds/'
for cycle in range(int(sys.argv[7])):
  for b in ('fix',):
    r('xcrun','simctl','install',u,B+b+'.app')
    app=r('xcrun','simctl','get_app_container',u,'com.pivi.dictus').stdout.strip(); sha=r('plutil','-extract','GitCommitSHA','raw',app+'/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist').stdout.strip()
    for sw in ('NO','YES'):
        r('xcrun','simctl','terminate',u,'local.trackpadhost'); s=r(H+'/switch.sh',u,sw); assert 'stored' in s.stdout and 'NOT' not in s.stdout,s
        r('xcrun','simctl','launch',u,'local.trackpadhost'); time.sleep(3.5)
        T=f'{out}/trace-{cycle+1}-{sha}-{"on" if sw=="YES" else "off"}.log'
        log=sp.Popen(['xcrun','simctl','spawn',u,'log','stream','--level','debug','--predicate','subsystem == "com.pivi.dictus" AND category == "trackpad"'],stdout=open(T,'w'),stderr=sp.DEVNULL); time.sleep(1.5)
        tr=lambda:[l for l in open(T,errors='replace').read().splitlines() if 'trackpad move' in l]
        r('axe','drag','--hold','.8','--start-x',str(x),'--start-y',str(y),'--end-x',str(x-30),'--end-y',str(y),'--duration','.5','--steps','30','--udid',u); time.sleep(.4) # warm-up after an install
        ok=tries=0
        while ok<int(n):
            tries+=1; assert tries<=3*int(n),'too many spoiled passes'
            open(C+'/cmd','w').write('69'); time.sleep(.4); c=carets()[-1].split(); m=len(tr()); drag(steps); time.sleep(.5); a=carets()[-1].split(); v=tr()[m:]
            g=lambda l,k:float(re.search(' '+k+r'=(-?[\d.]+)',l)[1]); d=lambda l:l[3][5:]+':'+l[4][4:]
            pace='/'.join(sorted({re.search('pace=([a-z]+)',l)[1] for l in v}))
            say(f'{sha} | {"on" if sw=="YES" else "off"} | {pace} | {d(c)} -> {d(a)} | '+' '.join(f'({g(l,"dx"):g},{g(l,"dy"):g},{g(l,"dt"):g})' for l in v))
            gaps=[g(l,'dt') for l in v][1:]; want='apple' if sw=='YES' else 'hex'
            bad=[w for w,k in (('start',d(c)!='3:13'),('moves',len(v)!=5),('pace',pace!=want),('gap',any(q<30 or q>100 for q in gaps))) if k]
            if not d(a).startswith('3:'): say('JUMP, load %.1f'%os.getloadavg()[0]); print('\n'.join(v),flush=True); log.terminate(); sys.exit(3)
            say(('SPOILED '+','.join(bad) if bad else 'valid')+', load %.1f'%os.getloadavg()[0]); ok+=not bad
        log.terminate()
