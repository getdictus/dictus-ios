#!/usr/bin/env python3
"""ui.py <udid> <keys.json> <tag> <endkey> <gap s> <word...> : one trial per word.
Types the word then the end key in one HID batch, waits 1 s, shoots, and compares the
suggestion bar with a shot of the empty bar taken before the word."""
import json, subprocess, sys, time, os
K='~/Library/Caches/k1410'
u,keyf,tag,end,gap=sys.argv[1:6]; words=sys.argv[6:]
m=json.load(open(keyf)); out=f'{K}/proofs/{tag}'; os.makedirs(out,exist_ok=True)
def bar(p):
    subprocess.run(['xcrun','simctl','io',u,'screenshot',p],check=True,capture_output=True)
    rd=lambda k: subprocess.run([K+'/bar',p,*map(str,m[k]),str(m['width'])],check=True,capture_output=True,text=True).stdout.strip()
    up='space' in rd('kbd').lower()
    return ('' if up else 'INVALID: no Dictus keyboard on screen ')+rd('bar')
def batch(keys):
    a=['axe','batch','--udid',u]
    for k in keys:
        x,y=m['keys'][k]; a+=['--step',f'touch -x {x} -y {y} --down','--step',f'touch -x {x} -y {y} --up']
        if float(gap)>0: a+=['--step',f'sleep {gap}']
    t=time.time(); r=subprocess.run(a,capture_output=True,text=True)
    return time.time()-t, r.returncode
for n,w in enumerate(words,1):
    dt,rc=batch(list(w)+([] if end=='none' else [end]))
    time.sleep(1.0)
    r=bar(f'{out}/{n:02d}-{w}.png')
    print(f'{tag} {n:02d} {w}+{end} batch={dt:.2f}s {"" if rc==0 else "INPUT FAILED "}{r}',flush=True)
    if end=='none' or rc: batch(['ret'])
