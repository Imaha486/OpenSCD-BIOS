# timer driven mode : timer period for every tempo value
ON=0
T=list(range(35,256))
def m(): return [0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]+[0x10,250,0x20,250]*30+[0xFF]
SOUNDS=[(0x01,[m()])]
ACTIONS=[(20,11,0,0)]+[(40+4*i,10,t,0) for i,t in enumerate(T)]
FRAMES=960
