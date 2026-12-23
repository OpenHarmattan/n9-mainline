import re
names=[l.strip() for l in open('ivts.txt')]
for n,f in enumerate(names,1):
    try: L=open(f'log/all/{n}/events.txt').read().splitlines()
    except OSError: print(n,f,'MISSING');continue
    P=[(float(l.split()[0]),*map(int,re.findall(r'=(\d+)',l)[1:])) for l in L if 'event type' in l]
    if not P: print(n,f.split('/')[-2:],'no plays',open(f'log/all/{n}/client.txt').read().replace('\n','; '));continue
    runs=[];s=p=P[0][0]
    for t,*_ in P[1:]:
        if t-p>.016: runs.append((s,p));s=t
        p=t
    runs.append((s,p));on=[(b-a)*1e3+6.5 for a,b in runs];off=[(c[0]-a[1])*1e3-6.5 for a,c in zip(runs,runs[1:])]
    print(n,'/'.join(f.split('/')[-2:]),'runs',len(runs),'on max %.0f total %.0f ms of %.0f'%(max(on),sum(on),(P[-1][0]-P[0][0])*1e3),'rest min %s'%(round(min(off)) if off else '-'),'zeros',sum(x[2]==0 for x in P),'ids',sorted({x[1] for x in P}))
