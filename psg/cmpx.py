#!/usr/bin/env python3
"""cmpx.py name [maxlines] : compare the PSG state per tick of the original and of our ROM for an experiment.
   Waveform contents are not compared (ours are approximations on purpose)."""
import sys
from view import load,frames
def states(fn):
    fs=frames(load(fn)); d={}; last=None
    for fr,s in fs: d[fr]=s
    return d,(max(d) if d else 0)
TOL=1   # our note table is computed, the original one deviates by one step in a few places
def norm(c):
    p,ctl,pan,nz,w=c
    on=ctl&0x80
    return (p if on else None, ctl&0x9F if on else 0, pan if on else None, nz if on and nz&0x80 else 0)
def main(name,lim=25,fa=None,fb=None):
    A,ea=states(fa or f'../build/px_{name}_o.psg'); B,eb=states(fb or f'../build/px_{name}_n.psg')
    a=b=None; nd=0; total=0
    def t0(D):          # first tick (after the BIOS start-up) on which a channel is switched on
        for t in sorted(D):
            if t>150 and any(D[t][c][1]&0x80 for c in range(6)): return t
        return 0
    sh=t0(B)-t0(A)
    B={t-sh:s for t,s in B.items()}
    for t in range(min(225,t0(A)-2),max(ea,eb)+1):
        if t in A: a=A[t]
        if t in B: b=B[t]
        if a is None or b is None: continue
        ds=[]
        for c in range(6):
            x=norm(a[c]); y=norm(b[c])
            if x!=y and not (x[1:]==y[1:] and x[0] is not None and y[0] is not None and abs(x[0]-y[0])<=TOL): ds.append('ch%d orig P=%s V=%02X pan=%s N=%02X | ours P=%s V=%02X pan=%s N=%02X'%(c+1,'%03X'%x[0] if x[0] is not None else '---',x[1],'%02X'%x[2] if x[2] is not None else '--',x[3],'%03X'%y[0] if y[0] is not None else '---',y[1],'%02X'%y[2] if y[2] is not None else '--',y[3]))
        total+=1
        if ds:
            nd+=1
            if nd<=lim: print('%4d '%t+'\n     '.join(ds))
    print('== %s: %d of %d ticks differ'%(name,nd,total))
if __name__=='__main__':
    if len(sys.argv)>3: main('files',int(sys.argv[3]),sys.argv[1],sys.argv[2])
    else: main(sys.argv[1],int(sys.argv[2]) if len(sys.argv)>2 else 25)
