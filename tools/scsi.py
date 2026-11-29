import sys,re
cur=None; out=[]
for l in open(sys.argv[1]):
    m=re.match(r'(\d+) W(\w)=(\w\w)',l)
    if not m: continue
    f,a,v=int(m.group(1)),m.group(2),m.group(3)
    if a=='1':
        if v=='81' and (cur is None or len(cur[1])>=6 or True) and (cur is None or cur[2]):
            cur=[f,[],False]; out.append(cur); continue
        if cur: cur[1].append(v)
    elif a=='0':
        if cur: cur[2]=True
    else:
        out.append([f,['reg%s=%s'%(a,v)],True]); cur=None
flt=sys.argv[2:] 
for f,c,_ in out:
    if not c: continue
    if c[0].startswith('reg'):
        if 'reg' in flt: print(f,c[0])
        continue
    if flt and c[0] not in flt and 'all' not in flt: continue
    print(f,' '.join(c))
