"""Stamp tyre shoulder grooves into atlas cell 27 after atlas.py."""
from PIL import Image
import numpy as np
from pathlib import Path
import sys
src=Path(sys.argv[1])
atlas=Image.open(src).convert('RGB')
y,x=np.mgrid[:256,:256]
u,v=(x/256-.025)/.95,(y/256-.025)/.95
# The 48 blocks wrap once around the tyre. The rows bend across each shoulder.
phase=48*u+1.7*abs(v-.6)+.24*(v<.6)
height=np.clip((np.cos(phase*2*np.pi)+.65)*2,0,1)*np.clip((.33-abs(v-.6))*21,0,1)
height+=.22*np.sin(v*410)*np.clip((.29-v)*10,0,1)
dy,dx=np.gradient(height)
n=np.stack((-dx*1.8,dy*1.8,np.ones_like(dx)),axis=2)
n/=np.linalg.norm(n,axis=2,keepdims=True)
atlas.paste(Image.fromarray((127.5+127*n).astype('uint8')),(768,768))
atlas.save(sys.argv[2],quality=90,method=3)

