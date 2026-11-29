# control flow: repeat (nested), call/return, segno / dal segno, jump  (addresses are patched: data starts at a known place)
# layout: index(2) + switch(1)+ptr(2) = seq at $8005
B=0x8005
H=[0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]
seq=H+[0xE3,3, 0x10,2, 0xE3,2, 0x20,2, 0xE4, 0xE4,     # c (d d) x3
       0xE3,0, 0x30,2, 0xE4,                              # count 0
       0xF0,0,0, 0x50,2, 0xF0,0,0,                        # call sub twice (patched)
       0xE2, 0x60,2, 0x70,2, 0xEF,0,0 ]                   # segno ... jump to tail
tail=[0x80,2,0xE1]                                        # tail: g, dal segno (loops forever)
sub=[0xB0,2,0xC0,2,0xF1]
p_sub=B+len(seq)+len(tail)
i=seq.index(0xF0); seq[i+1]=p_sub&255; seq[i+2]=p_sub>>8
i=seq.index(0xF0,i+1); seq[i+1]=p_sub&255; seq[i+2]=p_sub>>8
i=seq.index(0xEF); p_t=B+len(seq); seq[i+1]=p_t&255; seq[i+2]=p_t>>8
SOUNDS=[(0x01,[seq+tail+sub])]
ACTIONS=[(30,11,0,0),(140,16,0,0)]
FRAMES=200
