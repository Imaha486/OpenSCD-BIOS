#!/usr/bin/env python3
# Fit envelope parameters (in the documented user-envelope format) to the observed output of the
# built-in envelopes: level per tick at volume 31, key-off after 121 ticks.
import sys,json
sys.path.insert(0,'.')
from view import load,frames
def observed():
    fs=frames(load('../build/px_e5_o.psg'))
    envs=[[0,6,12],[1,7,13],[2,8,14],[3,9,15],[4,10],[5,11]]
    tl=[dict() for _ in range(6)]
    for fr,s in fs:
        for i in range(6): tl[i][fr]=s[i][1]&0x1F if s[i][1]&0x80 else 0
    out={}
    for ch in range(6):
        for k,e in enumerate(envs[ch]):
            st=241+k*260; v=0; vals=[]
            for f in range(st,st+240):
                if f in tl[ch]: v=tl[ch][f]
                vals.append(v)
            out[e]=vals
    return out
def lev(E): return max(0,min(31,E>>10))
def fit(vals,koff=121):
    """returns (items, release) ; items = list of ('L',E) or ('D',T,rate)"""
    pre=vals[:koff]
    items=[]; E=pre[0]<<10; items.append(('L',E)); k=1
    cands=sorted(set([0]+[s*m for m in (0x40,0x80,0x100,0x155,0x200,0x300,0x400,0x555,0x600,0x800,0xA00,0xC00,0x1000,0x1400,0x1800,0x2000,0x2800) for s in (1,-1)]+[s*i*0x20 for i in range(1,64) for s in (1,-1)]),key=abs)
    while k<koff:
        best=None
        for D in cands:
            e=E; n=0
            while k+n<koff:
                e2=max(0,min(0x7C00,e+D))
                if lev(e2)!=pre[k+n]: break
                e=e2; n+=1
            if n and (best is None or n>best[0]): best=(n,D,e)
        if best is None:
            E=pre[k]<<10; items.append(('L',E)); k+=1; continue
        n,D,E=best
        if k+n>=koff and D==0: break
        if D==0 and n<koff-k:
            items.append(('D',n,0))
        else: items.append(('D',n,D))
        k+=n
    # release
    post=vals[koff:]; rel=None
    for R in cands:
        if R>=0: continue
        e=E; ok=True
        for x in post[:40]:
            e=max(0,e+R)
            if lev(e)!=x: ok=False; break
        if ok: rel=R; break
    return items,rel,E
def sim(items,rel,n=240,koff=121):
    out=[]; q=list(items); E=0; T=0; D=0
    def nxt():
        nonlocal E,T,D,q
        while q:
            it=q.pop(0)
            if it[0]=='L': E=it[1]; return 'L'
            else: T=it[1]; D=it[2]; return 'D'
        T=-1; D=0; return None
    first=True
    for t in range(n):
        if t>=koff:
            E=max(0,E+rel)
        elif first:
            nxt(); first=False
        else:
            if T==0: 
                r=nxt()
                if r=='D': E=max(0,min(0x7C00,E+D)); T-=1
            elif T>0: E=max(0,min(0x7C00,E+D)); T-=1
        out.append(lev(E))
    return out
if __name__=='__main__':
    ob=observed(); res={}
    for e in range(16):
        items,rel,E=fit(ob[e])
        s=sim(items,rel if rel is not None else -0x7C00)
        ok=s==ob[e]
        print('env%2d rel=%s %s  %s'%(e,rel,'OK' if ok else 'MISMATCH at %d'%next(i for i in range(240) if s[i]!=ob[e][i]), items))
        res[e]=dict(items=items,rel=rel)
    json.dump(res,open('envfit.json','w'))
