import re,math,hashlib
U={}
for l in open('log/per-10000/events.txt'):
    m=re.search(r'upload id=(\d+) .*data=(\w+)',l)
    if m: U[int(m[1])]=bytes.fromhex(m[2])
def bits(d,o):
    r=[]
    for i in range(0,len(d),4):
        w=d[i:i+4]
        if o=='le32msb': w=w[::-1]
        for b in w: r+=[(b>>k)&1 for k in (range(8) if o=='lsb' else range(7,-1,-1))]
    return r
N=4896
def fit(b,cyc=1):
    x=[2*v-1 for v in b];a=sum(v*math.sin(2*math.pi*cyc*i/N) for i,v in enumerate(x))*2/N;c=sum(v*math.cos(2*math.pi*cyc*i/N) for i,v in enumerate(x))*2/N
    return a,c,sum(x)/N
def noise(b): # low-passed residual against the first 6 harmonics (24-bit double boxcar)
    x=[2*v-1 for v in b]
    for w in (24,24):
        s=sum(x[:w]);y=[]
        for i in range(N): y.append(s/w);s+=x[(i+w)%N]-x[i]
        x=y
    X=x[:];m=sum(X)/N
    for h in range(1,7):
        a=sum(v*math.sin(2*math.pi*h*i/N) for i,v in enumerate(x))*2/N;c=sum(v*math.cos(2*math.pi*h*i/N) for i,v in enumerate(x))*2/N
        X=[v-a*math.sin(2*math.pi*h*i/N)-c*math.cos(2*math.pi*h*i/N) for i,v in enumerate(X)]
    return math.sqrt(sum((v-m)**2 for v in X)/N)
print('period ms',N/750,'Hz',750000/N)
for i,d in sorted(U.items()):
    b=bits(d,'le32msb');a,c,m=fit(b)
    h2=math.hypot(*fit(b,2)[:2]);h3=math.hypot(*fit(b,3)[:2])
    print(i,'amp %.3f phase %4.0f dc %+.4f h2 %.3f h3 %.3f'%(math.hypot(a,c),math.degrees(math.atan2(c,a)),m,h2,h3),'ends',d[:4].hex(),d[-4:].hex(),'noise '+' '.join('%s=%.4f'%(o,noise(bits(d,o))) for o in ('le32msb','msb','lsb')) if i in(5,16,27) else '')
