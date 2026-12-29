"""Build round two sound in /content/p after rig.py sync. Measure encoded Oggs."""
from pathlib import Path
import json, subprocess as sp, sys
import numpy as np
import soundfile as sf

audio=Path("game/audio")
src=Path("tools/event/input")
if "--resume" not in sys.argv:
    sp.check_call("pip -q install kokoro-onnx && apt-get -qq install -y espeak-ng >/dev/null",shell=True)
    from kokoro_onnx import Kokoro
    files=['kokoro-v1.0.onnx','voices-v1.0.bin']
    for f in files:
        if not Path(f).exists():
            sp.check_call(['wget','-q','https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/'+f])
    k=Kokoro(*files)
    for line in ['Good pace','Keep pushing','On track','Well done','Last sector']:
        a,s=k.create(line+'.',voice='bm_george',speed=1.14,lang='en-us')
        sf.write(audio/(line.lower().replace(' ','_')+'.ogg'),a,s)
def take(name):
    a,s=sf.read(src/(name+'.wav'))
    assert s==48000
    return a.mean(axis=1)
def norm(f):
    p=sp.run(['ffmpeg','-hide_banner','-i',str(f),'-af','loudnorm=print_format=json','-f','null','-'],stderr=sp.PIPE,check=True)
    return float(json.loads(p.stderr.decode().split('[Parsed_loudnorm')[-1].split(']',1)[-1].strip())['input_i'])
def encode(f,a,s,target,loop):
    if loop:
        # Overlap the old tail with the head, and rotate the edit inside the file.
        n=int(s*(1.2 if f.stem=='theme' else .35))
        t=np.linspace(0,np.pi/2,n)
        a=np.r_[a[n:-n],a[-n:]*np.cos(t)+a[:n]*np.sin(t)]
        seams=a[1:]-a[:-1]
        mid=len(a)*2//3
        cut=mid+np.argmin(np.abs(seams[mid:mid+400])+np.abs(a[mid:mid+400]))+1
        a=np.roll(a,-cut)
    else:
        a[:100]*=np.linspace(0,1,100)
        a[-100:]*=np.linspace(1,0,100)
    sf.write('/content/measure.wav',a,s,subtype='FLOAT')
    loud=norm('/content/measure.wav')
    for _ in range(3):
        a*=10**((target-loud)/20)
        if abs(a).max()>.94: a=.94*np.tanh(a/.94)
        sf.write('/content/encoded.wav',a,s,subtype='FLOAT')
        sp.check_call(['ffmpeg','-v','error','-y','-i','/content/encoded.wav','-c:a','libvorbis','-q:a','4',str(f)])
        loud=norm(f)
        if abs(target-loud)<.2: break
    decoded,s=sf.read(f)
    print(f.stem,round(len(decoded)/s,2),loud,'LUFS',round(abs(decoded).max(),3),'peak','boundary',round(abs(decoded[0]-decoded[-1]),5) if loop else '-',flush=True)
cheers=take('cheers')
new={'crowd':take('crowd')[7*48000:],'cheer2':cheers[:300000],'cheer3':cheers[300000:590400],'theme':np.r_[take('theme'),take('extension')]}
for name in new:
    f=audio/(name+'.ogg')
    if not f.exists(): f.touch()
for f in sorted(audio.glob('*.ogg')):
    name=f.stem
    if name in ['go','beep']: continue
    if '--resume' in sys.argv and name not in ['theme','tightens','well_done','wind']: continue
    a,s=(new[name],48000) if name in new else sf.read(f)
    target={'crowd':-26,'cheer2':-26,'cheer3':-26,'theme':-23,'murmur':-30,'flags':-31,'rain':-30,'river':-30,'wind':-30,'snow':-30}.get(name,-18)
    encode(f,a,s,target,target!=-18)
