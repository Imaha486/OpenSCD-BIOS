# timer driven mode with system number 5 (1/300 s) : main and sub track speed
ON=0
SYSTEM=5
def m(n,o): return [0xF8,0,0xD0,0,0xDC,31,0xDD,0xFF,0xE5,0,0xE6,0,0xD0+o]+[n<<4,10,(n+2)<<4,10]*4+[0xFF]
SOUNDS=[(0x01,[m(1,4)]),(0x82,[m(1,5)])]
ACTIONS=[(30,11,0,0),(31,11,1,0)]
FRAMES=200
