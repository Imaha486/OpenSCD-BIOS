import sys
tags=[0x01,2,3,4,5,6,7,8,9,0xA,0xB,0xC,0xD,0x10,0x11,0x12,0x13,0x14,0x15,0x20,0x21,0x30,0x40,0xFF]
def split(fn):
    off=0x2000
    if '@' in fn: fn,o=fn.split('@'); off=int(o,16)
    d=open(fn,'rb').read()[off:]
    pos=0; out={}; prev=None
    for t in tags:
        i=d.find(bytes([0x7e,t]),pos)
        if i<0: break
        if prev is not None: out[prev]=d[pos:i]
        pos=i+2; prev=t
    return out
a=split(sys.argv[1]); b=split(sys.argv[2]) if len(sys.argv)>2 and sys.argv[2]!='-' else None
only=[int(x,16) for x in sys.argv[3:]]
for t in tags:
    if t not in a: continue
    if only and t not in only: continue
    x=a[t]
    if b is None:
        print('== %02X (%d)'%(t,len(x)))
        for i in range(0,len(x),32): print('  ',x[i:i+32].hex(' '))
    else:
        y=b.get(t,b'')
        if x==y: print('== %02X same (%d)'%(t,len(x))); continue
        print('== %02X DIFF (%d vs %d)'%(t,len(x),len(y)))
        for i in range(0,max(len(x),len(y)),16):
            if x[i:i+16]!=y[i:i+16]: print('  %04x O %-48s\n       M %s'%(i,x[i:i+16].hex(' '),y[i:i+16].hex(' ')))
