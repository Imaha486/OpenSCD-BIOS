# timer driven mode : timer period for many tempo values
ON=0
T=[35,36,37,38,39,40,42,45,50,55,65,70,80,100,110,130,150,180,220,240,250,255,34,20,0]
def m(): return [0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]+[0x10,200,0x20,200]*12+[0xFF]
SOUNDS=[(0x01,[m()])]
ACTIONS=[(20,11,0,0)]+[(40+8*i,10,t,0) for i,t in enumerate(T)]
FRAMES=280
