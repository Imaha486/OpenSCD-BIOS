# built-in envelopes 0..15 : one long note with gate (ratio 4 -> key off at half), on 2 channels to save time
def part(envs):
    a=[0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xD4,0xDE,4]
    for e in envs: a+=[0xE6,e,0x10,240,0x00,20]
    return a+[0xFF]
SOUNDS=[(0x3F,[part([0,6,12]),part([1,7,13]),part([2,8,14]),part([3,9,15]),part([4,10]),part([5,11])])]
ACTIONS=[(30,11,0,0)]
FRAMES=900
