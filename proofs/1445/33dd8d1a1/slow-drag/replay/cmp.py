"""Replays every received path through both versions, line below unknown then known; checks the simulator's result against the replay."""
import re,subprocess,sys,collections,os
P=[l.rstrip('\n').split(' | ') for f in sys.argv[1:] for l in open(f) if ' | ' in l]
tr=[re.findall(r'\((-?[\d.]+),(-?[\d.]+),(-?[\d.]+)\)',p[4]) for p in P]
open('received.txt','w').write('\n'.join(' '.join(','.join(m) for m in t) for t in tr)+'\n')
R={}
for k in '01':
    for v in ('489c1484','bb87eba0'): R[k,v]=[dict((x.split('=',1)[0].strip(),x.split('=',1)[1]) for x in l.split(' ; ')) for l in subprocess.run([f'./{v}/replay','file','received.txt'],capture_output=True,text=True,env=dict(os.environ,KNOWN=k)).stdout.splitlines()]
agree=0; out=open('table.txt','w')
for i,p in enumerate(P):
    v={'489c14844':'489c1484','bb87eba07':'bb87eba0'}[p[0]]; got=p[3].split(' -> ')[1]; rep=R['0',v][i][p[1]]; ok=rep.split(' ')[0]==got; agree+=ok
    print(f'{i+1} | {p[0]} | {p[1]} | {p[3]} | {p[4]} | how (replayed): {rep.split(" ",1)[1]} | replay agrees: {ok}',file=out)
print(len(P),'passes; replay ends on the same line and column:',agree)
for i,p in enumerate(P):
    v={'489c14844':'489c1484','bb87eba07':'bb87eba0'}[p[0]]; rep=R['0',v][i][p[1]].split(' ')[0]
    if rep[0]!=p[3].split(' -> ')[1][0]: print('LINE DISAGREES',i+1,p,rep)
for k in '01':
    for sw in ('off','on'):
        c=collections.Counter((R[k,'489c1484'][i][sw][0],R[k,'bb87eba0'][i][sw][0]) for i in range(len(P)))
        w=collections.Counter(re.sub(r', at.*\]','',R[k,v][i][sw].split(' ',1)[1])+' '+v for i in range(len(P)) for v in ('489c1484','bb87eba0'))
        same=sum(R[k,'489c1484'][i][sw]==R[k,'bb87eba0'][i][sw] for i in range(len(P)))
        print('below','known' if k=='1' else 'unknown','| switch',sw,'| (develop line, bb87 line):',dict(c),'| identical end and path',same,'|',dict(w))
