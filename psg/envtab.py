#!/usr/bin/env python3
# My own description of the 16 built-in envelopes, written from the measured output levels
# (see envfit.py / exps/e5.py).  Format: initial level, list of (ticks, change per tick), release rate.
# Units: $400 = one volume step.
L=lambda n: n*0x400
def env(l0,segs,rel): return dict(l0=l0,segs=segs,rel=rel)
def long(rate): return [(250,rate),(250,rate)]
# segs : (ticks, change per tick) or ('L', level).  The tick on which an item is fetched does not step.
ENVS=[
 env(L(31),[],-0x7C00),                                  # 0 : gate
 env(L(31),[(12,-0x200)],-0x600),                       # 1
 env(L(31),[(12,-0x200)],-0x300),                       # 2
 env(L(31),[(12,-0x200)],-0x100),                       # 3
 env(L(31),long(-0x80),-0x600),                         # 4
 env(L(31),long(-0x100),-0x100),                        # 5
 env(L(31),long(-0x200),-0x200),                        # 6
 env(L(11),[(2,0x2800)]+long(-0x80),-0x500),            # 7
 env(L(13),[(3,0x1800)]+long(-0x80),-0x500),            # 8
 env(L(7),[(1,0x6000),(2,-0x200),(8,-0x400),(48,0x80)],-0x500),   # 9
 env(L(1),[(3,0x2800),(3,-0x200)],-0x300),              # 10
 env(L(0),[(1,0),('L',L(31))]+long(-0x40),-0x300),      # 11
 env(L(0),[(1,0),('L',L(26)),(120,0x60)],-0x600),       # 12
 env(L(31),[(4,-0x800)]+long(-0xC0),-0xC0),             # 13
 env(L(31),[(8,-0x800)]+long(-0xC0),-0xC0),             # 14
 env(L(31),[(5,-0x400),('L',L(28)),(5,-0x400),('L',L(25)),(5,-0x400),('L',L(22)),(5,-0x400),('L',L(19)),(5,-0x400),('L',L(16)),(5,-0x400)]+long(-0x100),-0x100),  # 15
]
def sim(e,n=240,koff=121):
    out=[]; E=e['l0']; q=list(e['segs']); T=0; D=0
    for t in range(n):
        if t>=koff: E=max(0,E+e['rel'])
        elif t>0:
            if T>0: E=max(0,min(0x7C00,E+D)); T-=1
            else:
                while q:
                    it=q.pop(0)
                    if it[0]=='L': E=it[1]
                    else: T,D=it; break
        else:
            while q:
                it=q.pop(0)
                if it[0]=='L': E=it[1]
                else: T,D=it; break
        out.append(max(0,min(31,E>>10)))
    return out
def data(e):
    """the documented user-envelope format: FB lo hi = release, FC lo hi = level, time lo hi = step, FF = end"""
    b=[0xFB,e['rel']&255,(e['rel']>>8)&255,0xFC,e['l0']&255,e['l0']>>8]
    for it in e['segs']:
        if it[0]=='L': b+=[0xFC,it[1]&255,it[1]>>8]
        else: b+=[it[0],it[1]&255,(it[1]>>8)&255]
    return b+[0xFF]
if __name__=='__main__':
    import envfit
    ob=envfit.observed()
    for i,e in enumerate(ENVS):
        s=sim(e); bad=[k for k in range(240) if s[k]!=ob[i][k]]
        print('env%2d %s'%(i,'exact' if not bad else 'differs at %d ticks, first %d: mine %s orig %s'%(len(bad),bad[0],s[max(0,bad[0]-2):bad[0]+8],ob[i][max(0,bad[0]-2):bad[0]+8])))
    print(sum(len(data(e)) for e in ENVS),'bytes')
