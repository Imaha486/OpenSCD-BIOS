#!/usr/bin/env python3
# decode System Card PSG driver sequence data (format per the Hu7 "PSG Driver" manual)
import sys,struct
d=open(sys.argv[1],'rb').read()
off=int(sys.argv[2],16); base=int(sys.argv[3],16)   # file offset of the bank, cpu address of bank
def rd(a): return d[off+a-base]
def rw(a): return rd(a)|(rd(a+1)<<8)
P1={0xD0:'timebase',0xDB:'tempo',0xDC:'vol',0xDD:'pan',0xDE:'ratio',0xDF:'relvol',0xE3:'rep',0xE5:'wave',0xE6:'env',0xE7:'fm',0xE8:'fmdelay',0xE9:'fmcorr',0xEA:'pe',0xEB:'pedelay',0xEC:'detune',0xED:'sweep',0xEE:'sweeptime',0xF2:'transpose',0xF3:'reltrans',0xF4:'abstrans',0xF5:'volchg',0xF6:'panR',0xF7:'panL',0xF8:'mode',0xFE:'fade'}
P0={0xD8:'oct+',0xD9:'oct-',0xDA:'tie',0xE1:'dalsegno',0xE2:'segno',0xE4:'repend',0xF1:'ret',0xFF:'END'}
N=['r','c','c#','d','d#','e','f','f#','g','g#','a','a#','b','?D','?E','?F']
def seq(a,lim=400):
    out=[];tb=None;n=0
    while n<lim:
        c=rd(a); n+=1
        if c in P1: v=rd(a+1); out.append('%s=%d'%(P1[c],v if c not in(0xDF,0xEC,0xED,0xF2,0xF3,0xF4,0xF5,0xF6,0xF7) else (v-256 if v>127 else v))); a+=2; 
        elif c in P0:
            out.append(P0[c]); a+=1
            if c in(0xFF,0xF1,0xE1): break
        elif 0xD1<=c<=0xD7: out.append('o%d'%(c-0xD0)); a+=1
        elif c in(0xEF,0xF0): out.append('%s->%04X'%('jmp' if c==0xEF else 'call',rw(a+1))); a+=3; 
        elif c<0xD0: out.append('%s.%X'%(N[c>>4],c&15)); a+=1   # may be followed by a length byte in direct mode
        else: out.append('?%02X'%c); a+=1
    return ' '.join(out)
def raw(a,n): return ' '.join('%02X'%rd(a+i) for i in range(n))
def sound(no,tbl):
    p=rw(tbl+no*2); sw=rd(p)
    print('sound %02X @%04X switch=%02X (%s%s) ch:%s'%(no,p,sw,'sub' if sw&0x80 else 'main',' debug' if sw&0x40 else '',[i+1 for i in range(6) if sw>>i&1]))
    q=p+1
    for i in range(6):
        if sw>>i&1:
            a=rw(q); q+=2
            print('  ch%d @%04X raw: %s'%(i+1,a,raw(a,48)))
            print('       ',seq(a,60))
if __name__=='__main__':
    for s in sys.argv[5:]: sound(int(s,16),int(sys.argv[4],16))
