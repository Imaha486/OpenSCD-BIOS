#!/usr/bin/env python3
"""Generate the data tables of the PSG driver (src/psgtbl.inc).

 * note periods    : equal temperament, computed
 * envelopes 0-15  : psg/envtab.py - parameters fitted by hand to the *measured* output of the
                     built-in envelopes (level per tick), written in the documented envelope format
 * waveforms 0-44  : additive synthesis from a coarse harmonic recipe (psg/waverecipe.py).
                     The recipe only keeps the strength of the first 8 harmonics in 8 steps; phases are
                     our own choice, so the sample values differ from the original tables on purpose.
"""
import sys,math,os
sys.path.insert(0,os.path.join(os.path.dirname(__file__),'..','psg'))
import envtab,waverecipe
out=[]
def words(name,vals):
    out.append(name+':')
    for i in range(0,len(vals),12): out.append('        .word '+','.join('$%04X'%v for v in vals[i:i+12]))
def bytes_(name,vals):
    if name: out.append(name+':')
    for i in range(0,len(vals),16): out.append('        .byte '+','.join('$%02X'%(v&255) for v in vals[i:i+16]))
per=[]
for o in range(1,8):
    for n in range(12):
        f=440.0*2**((n-9)/12+(o-4))
        per.append(round(3580300/32/f))
words('psg_freq',per)
out.append('psg_envidx:'); out.append('        .word '+','.join('psg_env%d'%i for i in range(16)))
for i,e in enumerate(envtab.ENVS): bytes_('psg_env%d'%i,envtab.data(e))
out.append('psg_waves:')
for i in range(45): bytes_(None,waverecipe.wave(i))
open(sys.argv[1],'w').write('\n'.join(out)+'\n')
print('psg tables:',len(per)*2+sum(len(envtab.data(e)) for e in envtab.ENVS)+32+45*32,'bytes')
