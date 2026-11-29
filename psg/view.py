#!/usr/bin/env python3
"""view.py file.psg [-r]  : per-frame PSG channel state changes (frame numbers relative to the first write)
   line: frame ch: P=period V=reg4 pan=reg5 N=noise  (+W when wave data was written, with the 32 values)"""
import sys,re
USE_TIME=False      # True : ticks from the time stamps (for games, which may touch the vsync counter)
def load(fn):
    """events as (tick, register, value).  Ticks come from the BIOS vsync counter (i=) that is logged with
    every write, or from the time stamps (us=) when USE_TIME is set."""
    raw=[]; ic=[]
    for l in open(fn):
        m=re.match(r'(\d+) (\w)=(\w\w)(?: i=(\d+))?(?:.* us=(\d+))?',l)
        if m:
            raw.append((int(m.group(1)),int(m.group(2),16),int(m.group(3),16),int(m.group(5)) if m.group(5) else None))
            ic.append(int(m.group(4)) if m.group(4) else None)
    if raw and ic[-1] is not None and not USE_TIME:
        out=[]; last=None; base=0
        for (f,r,v,t),i in zip(raw,ic):
            if last is not None and i<last-128: base+=256
            last=i; out.append((base+i,r,v))
        return out
    if not raw or raw[-1][3] is None: return [(f,r,v) for f,r,v,_ in raw]
    T=1000000*455*263/7159090.0/2*2/ (455*263/ (455*263))      # one frame : 263 lines of 455 master clock * 3 ... measured below
    # measure the frame period from the log itself
    f0,t0=raw[0][0],raw[0][3]; f1,t1=raw[-1][0],raw[-1][3]
    T=(t1-t0)/max(1,(f1-f0)) if f1>f0 else 16715.0
    T=16715.4 if abs(T-16715.4)<60 else T
    # the writes of a driver call sit in a short burst after the interrupt : put the tick boundary into the largest gap
    hist=[0]*64
    perf={}
    for f,r,v,t in raw: perf[f]=perf.get(f,0)+1
    for f,r,v,t in raw:
        if perf[f]<150: hist[int((t%T)/T*64)%64]+=1      # leave the initialisation bursts out
    # the driver writes in a short burst after the interrupt : put the tick boundary into the largest gap
    best=(0,0)
    for st in range(64):
        n=0
        while n<64 and hist[(st+n)%64]==0: n+=1
        if n>best[0]: best=(n,st)
    ph=((best[1]+best[0]*0.75)%64)/64*T
    return [(int((t-ph)//T),r,v) for f,r,v,t in raw]
def frames(ev,skip_init=True):
    """returns list of (frame, {ch:state}) with state=(period,ctl,pan,noise,wave tuple or None), plus global (mainvol,lfo)"""
    ch=0; st=[dict(p=0,c=0,pan=0,n=0,w=[]) for _ in range(6)]; g=dict(mv=None,lf=None,lc=None)
    out=[]; cur=None; snap=None; wbuf=[[] for _ in range(6)]
    f0=ev[0][0] if ev else 0
    def flush(fr):
        s=tuple((c['p'],c['c'],c['pan'],c['n'],tuple(c['w'])) for c in st)+((g['mv'],g['lf'],g['lc']),)
        out.append((fr-f0,s))
    for fr,r,v in ev:
        if cur is not None and fr!=cur: flush(cur)
        cur=fr
        if r==0: ch=v&7
        elif r==1: g['mv']=v
        elif r==8: g['lf']=v
        elif r==9: g['lc']=v
        elif ch<6:
            c=st[ch]
            if r==2: c['p']=(c['p']&0xF00)|v
            elif r==3: c['p']=(c['p']&0xFF)|((v&15)<<8)
            elif r==4:
                if v&0x40 and not v&0x80: wbuf[ch]=[]     # wave index reset
                c['c']=v
            elif r==5: c['pan']=v
            elif r==6:
                wbuf[ch].append(v)
                if len(wbuf[ch])==32: c['w']=list(wbuf[ch]); wbuf[ch]=[]
            elif r==7: c['n']=v
    if cur is not None: flush(cur)
    return out
def show(fn,lim=100000,waves=False,frm=0,to=10**9):
    fs=frames(load(fn)); prev=None; n=0
    for fr,s in fs:
        if fr<frm or fr>to: prev=s; continue
        parts=[]
        for i in range(6):
            if prev is None or s[i]!=prev[i]:
                p,c,pan,nz,w=s[i]
                t='ch%d P=%03X V=%02X pan=%02X'%(i+1,p,c,pan)
                if nz: t+=' N=%02X'%nz
                if prev is None or w!=prev[i][4]: t+=' W'+(':'+''.join('%02X'%x for x in w) if waves else '')
                parts.append(t)
        if prev is None or s[6]!=prev[6]: parts.append('G=%s'%(s[6],))
        if parts: print('%5d '%fr+' | '.join(parts)); n+=1
        prev=s
        if n>=lim: break
if __name__=='__main__':
    a=sys.argv[1:]; w='-w' in a; a=[x for x in a if x!='-w']
    show(a[0],waves=w,frm=int(a[1]) if len(a)>1 else 0,to=int(a[2]) if len(a)>2 else 10**9)
