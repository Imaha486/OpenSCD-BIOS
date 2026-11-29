import sys,cmath,math
sys.path.insert(0,'.')
from view import load
def observed(fn='../build/px_e6_o.psg'):
    ev=load(fn); ch=0; buf=[[] for _ in range(6)]; seq=[[] for _ in range(6)]
    for fr,r,v in ev:
        if fr<230: 
            if r==0: ch=v&7
            continue
        if r==0: ch=v&7
        elif r==4 and v==0x40 and ch<6: buf[ch]=[]
        elif r==6 and ch<6:
            buf[ch].append(v&31)
            if len(buf[ch])==32: seq[ch].append(tuple(buf[ch])); buf[ch]=[]
    w={}
    for c in range(6):
        for k,x in enumerate(seq[c]): w[c+6*k]=x
    return w
def harm(w,n=8):
    m=sum(w)/32
    out=[]
    for h in range(1,n+1):
        c=sum((w[i]-m)*cmath.exp(-2j*math.pi*h*i/32) for i in range(32))/16
        out.append(c)
    return out
if __name__=='__main__':
    w=observed()
    print(len(w),'waves seen:',sorted(w))
    for i in sorted(w):
        h=harm(w[i]); a=[abs(x) for x in h]; mx=max(a) or 1
        print('%2d min%2d max%2d  h:'%(i,min(w[i]),max(w[i])),' '.join('%3d'%round(x/mx*99) for x in a))
