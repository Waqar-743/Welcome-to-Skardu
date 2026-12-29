import subprocess as sp
sp.check_call("pip -q install kokoro-onnx soundfile && apt-get -qq install -y espeak-ng >/dev/null",shell=True)
import soundfile as sf
from kokoro_onnx import Kokoro
files=['kokoro-v1.0.onnx','voices-v1.0.bin']
for f in files:
 sp.check_call(['wget','-q','https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/'+f])
k=Kokoro(*files)
for line in ['Get ready','Checkpoint','New record','Stage complete','Shah baash','Tay yaar','Crest','Bumps','Tightens']+[d+' '+str(i) for d in ['Left','Right'] for i in range(1,7)]:
 a,s=k.create(line+'.',voice='bm_george' if line[0:4] in ['Get ','Chec','New ','Stag','Shah','Tay '] else 'af_heart',speed=1.14,lang='en-us')
 sf.write('out/'+line.lower().replace(' ','_')+'.ogg',a,s)

