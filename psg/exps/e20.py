# timer driven mode : when is the timer period written (PSG_TEMPO while playing / while silent)
ON=0
def m(): return [0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD4]+[0x10,10,0x20,10]*6+[0xFF]
SOUNDS=[(0x01,[m()]),(0x82,[m()])]
ACTIONS=[(20,10,90,0),(40,11,0,0),(70,10,120,0),(150,10,60,0),(170,11,1,0),(230,10,200,0),(250,11,0,0)]
FRAMES=330
