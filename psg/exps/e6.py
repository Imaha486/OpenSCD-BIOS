# built-in waves 0..44 (and what happens for 45+ without PSG_WAVE)
def part(ws):
    a=[0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE6,0,0xD4]
    for w in ws: a+=[0xE5,w,0x10,3]
    return a+[0xFF]
SOUNDS=[(0x3F,[part(range(i,45,6)) for i in range(6)])]
ACTIONS=[(30,11,0,0)]
FRAMES=120
