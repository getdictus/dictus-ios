"""Split the pure waits (a call that is only a wait loop) by what the logs show running meanwhile."""
import json,re,sys
sys.path.insert(0,sys.argv[1]); import scan
from multiprocessing import Pool
import os
HEAVY=re.compile(r'xcodebuild (?!-version)|swift (test|build)|cargo (build|test|run|check|clippy)|tauri (dev|build)|simulator-smoke-test\.sh|keyboard-bench/run\.sh')
LOOPS=re.compile(r'(until|while) .*?done',re.S)
def heavy(path):
    calls,ends={},{}
    for line in open(path,errors='replace'):
        if '"tool_' not in line and 'task-notification' not in line: continue
        try:d=json.loads(line)
        except ValueError: continue
        ts=d.get('timestamp'); m=d.get('message'); c=m.get('content') if isinstance(m,dict) else None
        if not ts: continue
        for b in c if isinstance(c,list) else []:
            if not isinstance(b,dict): continue
            if b.get('type')=='tool_use':
                inp=b.get('input') or {}; cmd=str(inp.get('command',''))
                if HEAVY.search(LOOPS.sub('',cmd)):
                    calls[b['id']]=[ts,bool(inp.get('run_in_background')),bool(scan.WAIT.search(cmd) and scan.LOOP.search(cmd))]
            elif b.get('type')=='tool_result' and b.get('tool_use_id') in calls:
                i=b['tool_use_id']
                if not calls[i][1] and 'moved to the background' not in json.dumps(b.get('content')): ends[i]=ts
        for i in re.findall(r'<tool-use-id>([^<]+)',line) if 'task-notification' in line else []:
            if i in calls: ends.setdefault(i,ts)
    return [(scan.when(v[0]).timestamp(),scan.when(ends[i]).timestamp(),os.path.basename(path),v[2]) for i,v in calls.items() if i in ends]
if __name__=='__main__':
    files=[os.path.join(d,f) for d,_,fs in os.walk(scan.ROOT) for f in fs if f.endswith('.jsonl') and os.path.getmtime(os.path.join(d,f))>scan.LO.timestamp()]
    with Pool(3) as p: H=[h for part in p.imap_unordered(heavy,files) for h in part]
    rows=json.load(open(sys.argv[1]+'/rows.json')); print('heavy intervals',len(H))
    for bg in (False,True):
        n=0;tot=0;detail=[];b=dict(other=0,own=0,unsure=0,none=0); mixed=0;mixed_h=0;t_out=0
        for r in rows:
            if r['bg']!=bg or r['dur'] is None: continue
            rest=LOOPS.sub('',r['cmd']); 
            words=re.sub(r'\b(S|SP|O|U|R)=\S+|date[^;\n]*|echo[^;\n]*|cat /tmp/swipe[^;\n]*|pgrep[^;\n]*|sleep \d+|cd \S+|&&|\|\||[;\n]','',rest).strip()
            if not LOOPS.search(r['cmd']) or words: mixed+=1;mixed_h+=r['dur'];continue
            if '%H%M' in r['cmd'] and '-ge' in r['cmd']: print('left out, waits for a set hour:',round(r['dur']),'s');continue
            before=dict(b);n+=1;tot+=r['dur']; t0=scan.when(r['start']).timestamp()
            if r['dur']>=3595: t_out+=1
            for k in range(int(r['dur']/5)):
                t=t0+5*k; a=[h for h in H if h[0]<=t<h[1]]
                if any(h[2]!=r['session'] and not h[3] for h in a): b['other']+=5
                elif any(h[2]==r['session'] and not h[3] for h in a): b['own']+=5
                elif a: b['unsure']+=5
                else: b['none']+=5
            detail.append((round(r['dur']),{k:b[k]-before[k] for k in b}))
        print('background' if bg else 'foreground','pure waits',n,'h',round(tot/3600,2),{k:round(v/3600,2) for k,v in b.items()},'ran an hour or more',t_out,'| mixed calls',mixed,'h',round(mixed_h/3600,2))
        print(sorted(detail,key=lambda d:-d[0])[:6])
