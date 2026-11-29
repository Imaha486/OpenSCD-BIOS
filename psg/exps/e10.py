# noise mode and percussion mode on channels 5/6 (and what mode 2 / 1 do on channel 1), no PSG_PC call
def n(mode,notes,extra=[]):
    a=[0xF8,mode,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]+extra
    for x in notes: a+=[x<<4,6]
    return a+[0xFF]
SOUNDS=[(0x31,[n(2,range(1,13)),n(2,range(1,13)),n(1,range(1,13))]),
        (0x30,[n(2,[1,2,3],[0xD2])+[], n(2,[1,2,3],[0xD6])])]
ACTIONS=[(30,11,0,0),(140,11,1,0)]
FRAMES=220
