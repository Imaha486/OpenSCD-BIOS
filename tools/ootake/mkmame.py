#!/usr/bin/env python3
import sys,os,re
d=sys.argv[1]
src=[l for l in open([os.path.join(d,f) for f in os.listdir(d) if f.endswith('.cue') and not f.startswith('mame')][0]).read().splitlines() if l.startswith('FILE')]
out=[]
for l in src:
    fn=re.search(r'"(.+)"',l).group(1); no=int(fn[5:7])
    if fn.endswith('.wav'):
        out+=['FILE "%s" WAVE'%fn,'  TRACK %02d AUDIO'%no,'    INDEX 01 00:00:00']
    else:
        out+=['FILE "%s" BINARY'%fn,'  TRACK %02d MODE1/2048'%no,'    INDEX 01 00:00:00']
open(os.path.join(d,'mame.cue'),'w').write('\n'.join(out)+'\n')
