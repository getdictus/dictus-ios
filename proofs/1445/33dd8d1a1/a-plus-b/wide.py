import collections
dev=[l.rstrip().split(';') for l in open('wide-489c1484.txt')]
print(len(dev),'drags in the wide grid, x 2 switches')
for v in ('bb87eba0','literal','origin'):
    c=collections.Counter(); n=collections.Counter(); ex={}
    for a,b in zip(dev,open(f'wide-{v}.txt')):
        b=b.rstrip().split(';'); stop='a stop over 100 ms' if int(a[2])>100 else 'no stop over 100 ms'
        for i,sw in ((0,'off'),(1,'on')):
            x=a[5].split('|')[i].split(','); y=b[5].split('|')[i].split(','); k=(a[0],stop); n[k]+=1
            if y[0]!=x[0]:
                q='slope so far UNDER 21.8' if float(y[1])<21.8 else 'slope so far 21.8 or more'; c[k+(q,)]+=1; ex.setdefault(k+(q,),[]).append((float(y[1]),sw,b,x))
    print('==',v)
    for k in sorted(n): print('  ',k,n[k],{q[2]:c[q] for q in c if q[:2]==k})
    for k in ex:
        if 'UNDER' in k[2] or v!='bb87eba0': print('   lowest',k,min(ex[k],key=lambda e:e[0]))
