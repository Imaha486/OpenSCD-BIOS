#!/usr/bin/env python3
# mkoo.py <title in TocDB> <outdir> <trackno=iso> ...  : build an Ootake-style installed CD folder with the real TOC
import sys,re,os,struct
title,out=sys.argv[1],sys.argv[2]
isos=dict((int(a.split('=')[0]),a.split('=')[1]) for a in sys.argv[3:])
src=open(os.environ.get('TOCDB','TocDB.txt'),encoding='utf-8',errors='replace').read()   # Ootake's Source/Ootake/TocDB.cpp converted to UTF-8
i=src.index('"%s"'%title)
blk=src[i:src.index('}\n\t}',i)]
tr=[[int(x,16) for x in m.group(1).split(',')] for m in re.finditer(r'\{([^{}]+)\}',blk)]
toc=[(t[0],t[1],(t[5]<<16)|(t[6]<<8)|t[7]) for t in tr]   # no, audio, lba
os.makedirs(out,exist_ok=True)
cue=[]; mcue=[]
lead=toc[-1][2]
for k,(no,audio,lba) in enumerate(toc[:-1]):
    nxt=toc[k+1][2]
    secs=nxt-lba
    if audio:
        fn='Track%02d.wav'%no
        n=secs*2352
        with open(os.path.join(out,fn),'wb') as f:
            f.write(b'RIFF'+struct.pack('<I',n+36)+b'WAVEfmt '+struct.pack('<IHHIIHH',16,1,2,44100,176400,4,16)+b'data'+struct.pack('<I',n))
            f.truncate(n+44)
        cue+=['FILE "%s" WAVE'%fn,'  TRACK %02d AUDIO'%no,'    INDEX 01 00:00:00']
    else:
        fn='Track%02d.iso'%no
        p=os.path.join(out,fn)
        if no in isos:
            d=open(isos[no],'rb').read()
            print('track',no,'iso sectors',len(d)//2048,'toc gap',secs)
            d=d[:secs*2048]
            open(p,'wb').write(d)
            with open(p,'ab') as f: f.truncate(secs*2048)
        else:
            with open(p,'wb') as f: f.truncate(secs*2048)
        cue+=['FILE "%s" BINARY'%fn,'  TRACK %02d MODE1/2048'%no,'    INDEX 01 00:00:00']
open(os.path.join(out,title+'.cue'),'w',newline='\r\n').write('REM ver306\n'+'\n'.join(cue)+'\n')
print(title,len(toc)-1,'tracks, leadout',lead)
