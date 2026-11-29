#!/usr/bin/env python3
"""PSG driver experiment harness.
   exp.py name  : imports exps/<name>.py which defines
     SOUNDS = [ (switch, [bytes per enabled channel, low channel first]) , ... ]
     ACTIONS = [ (frame, dh, al, ah), ... ]      frame counted from program start (vsync ticks)
     optional: SYSTEM=2, ON=1, WAVES=bytes, ENVS=[bytes..], FMS=[..], PES=[..], PCS=[..], FRAMES=600
   builds a test CD, runs it on both ROMs under MAME and writes build/px_<name>_{o,n}.psg
"""
import sys,os,subprocess,importlib.util,struct
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ORIG=os.environ.get('SYSCARD3','')   # path of an original System Card 3.0 image (not included)
def build(name):
    spec=importlib.util.spec_from_file_location('e',f'{R}/psg/exps/{name}.py'); m=importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    org=0x8000; blob=bytearray()
    def here(): return org+len(blob)
    snd=m.SOUNDS
    idx_at=here(); blob+=bytes(2*len(snd))
    for i,(sw,chs) in enumerate(snd):
        struct.pack_into('<H',blob,i*2,here())
        tbl=here(); blob.append(sw); blob+=bytes(2*len(chs))
        for k,c in enumerate(chs):
            struct.pack_into('<H',blob,tbl-org+1+k*2,here()); blob+=bytes(c)
    def table(lst):
        t=here(); blob.extend(bytes(2*len(lst)))
        for k,c in enumerate(lst):
            struct.pack_into('<H',blob,t-org+k*2,here()); blob.extend(bytes(c))
        return t
    setup=[(2,getattr(m,'SYSTEM',2),0),(3,0x82,0x83),(4,idx_at&255,idx_at>>8)]
    if hasattr(m,'WAVES'):
        w=here(); blob+=bytes(m.WAVES); setup.append((5,w&255,w>>8))
    for nm,fn in (('ENVS',6),('FMS',7),('PES',8),('PCS',9)):
        if hasattr(m,nm):
            t=table(getattr(m,nm)); setup.append((fn,t&255,t>>8))
    setup+=list(getattr(m,'SETUP',[]))
    setup.append((0,getattr(m,'ON',1),0))
    acts=sorted(m.ACTIONS)
    s=['.setcpu "huc6280"','.include "../src/defs.inc"','.include "bios.inc"','.org $4000','start:  jsr ex_irqon','        cli']
    def call(dh,al,ah):
        return [f'        lda #${al&255:02X}',' sta _al',f'        lda #${ah&255:02X}',' sta _ah',f'        lda #${dh:02X}',' sta _dh','        jsr psg_bios',
                '        php',' phx',' ldx res_p',' sta $7000,x',' pla',' sta $7001,x',' tya',' sta $7002,x',' pla',' sta $7003,x',
                ' lda _al',' sta $7004,x',' lda _ah',' sta $7005,x',' txa',' clc',' adc #8',' sta res_p']
    for a in setup: s+=call(*a)
    s+=['        lda irq_cnt',' sta t0',' stz tick',' stz tick+1']
    for (fr,dh,al,ah) in acts:
        s+=[f'        lda #<{fr}',' sta tgt',f'        lda #>{fr}',' sta tgt+1','        jsr waitf']+call(dh,al,ah)
    s+=[':       bra :-',
        'waitf:  lda tick+1',' cmp tgt+1',' bcc @w',' bne @r',' lda tick',' cmp tgt',' bcs @r',
        '@w:     lda irq_cnt','@x:     cmp irq_cnt',' beq @x',' inc tick',' bne waitf',' inc tick+1',' bra waitf','@r:     rts',
        't0: .byte 0','tick: .word 0','tgt: .word 0','res_p: .byte 0',
        '        .res $8000-*, 0']
    for i in range(0,len(blob),16): s.append('        .byte '+','.join('$%02X'%b for b in blob[i:i+16]))
    open(f'{R}/test/px_{name}.s','w').write('\n'.join(x if x.startswith(('.','start','waitf','@',':','t0','tick','tgt','res_p')) or x.startswith('        ') else '        '+x.strip() for x in s)+'\n')
    subprocess.run([f'{R}/test/mk.sh',f'px_{name}'],check=True,stdout=subprocess.DEVNULL)
    return getattr(m,'FRAMES',600)
def run(name,frames,which):
    env=dict(os.environ,T_PSG='1'); ps=[]
    for tag,rom in (('o',ORIG or f'{R}/orig/syscard3.pce'),('n',f'{R}/build/openscd.pce')):
        if tag not in which: continue
        ps.append(subprocess.Popen([f'{R}/tools/run.sh',rom,f'{R}/build/d_px_{name}/test.cue',f'{R}/build/px_{name}_{tag}',str(frames)],env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL))
    for p in ps: p.wait()
if __name__=='__main__':
    name=sys.argv[1]; which=sys.argv[2] if len(sys.argv)>2 else 'on'
    fr=build(name); run(name,fr+260,which)
