import subprocess,sys,threading,time
O='<work>/'; D=float(sys.argv[1]); t0=time.time(); r=[]
def w():
    while time.time()-t0<D:
        a=time.time(); subprocess.run([O+'churn.sh'],stderr=subprocess.DEVNULL); r.append((time.time()-a,a))
def top():
    while time.time()-t0<D:
        a=time.time(); x=subprocess.run('ps -Aro pcpu,stat,comm | head -8',shell=True,capture_output=True,text=True).stdout; d=time.time()-a
        if d>1.5: print('ps itself took %.1f s from %s'%(d,time.strftime('%T',time.localtime(a)))); print(x,flush=True)
        time.sleep(.5)
T=[threading.Thread(target=w) for _ in range(4)]+[threading.Thread(target=top)]; [x.start() for x in T]; [x.join() for x in T]
d=sorted(x[0] for x in r); print('no heavy.sh: runs',len(d),'median %.2f max %.2f'%(d[len(d)//2],d[-1]),'over 1.5 s at',sorted({time.strftime('%T',time.localtime(a)) for x,a in r if x>1.5}))
