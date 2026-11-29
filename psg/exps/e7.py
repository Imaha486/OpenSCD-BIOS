# FM (vibrato) with built-in numbers, delay and correction; no PSG_FM call
def part(l):
    a=[0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]
    for (fm,dl,co,o) in l: a+=[0xD0+o,0xE7,fm,0xE8,dl,0xE9,co,0x10,60,0x00,4]
    return a+[0xFF]
SOUNDS=[(0x3F,[part([(0,0,0,4),(0,10,0,4),(0,0,0,2),(0,0,0,6)]),part([(1,0,0,4),(2,0,0,4),(3,0,0,4),(4,0,0,4)]),
               part([(0,0,1,4),(0,0,2,4),(0,0,4,4),(0,0,5,4)]),part([(0,0,7,4),(0,0,4,2),(0,0,4,6),(0,0,2,6)]),
               part([(5,0,0,4),(6,0,0,4),(7,0,0,4),(8,0,0,4)]),part([(9,0,0,4),(15,0,0,4),(16,0,0,4),(40,0,0,4)])])]
ACTIONS=[(30,11,0,0)]
FRAMES=330
