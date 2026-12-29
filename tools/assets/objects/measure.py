"""Measure 1280x720 showcase foliage, excluding sky and neutral pixels.
Rows alternate near and far for poplar, apricot then willow.
Values are medians within five-percentile bands of the green channel.
"""
from PIL import Image
import numpy as np
a=np.array(Image.open('build/shots/objects_pairs.png'))[:,:,:3].astype(float)
for i,x in enumerate([215,385,555,725,895,1065]):
 b=a[[170,170,417,417,372,372][i]:[414,414,473,473,470,470][i],x-([21,21,43,43,64,64][i]):x+[21,21,43,43,64,64][i]].reshape(-1,3)
 b=b[(b[:,1]>1.25*b[:,2])&(b[:,0]>1.12*b[:,2])]
 print(i,len(b),[np.median(b[(b[:,1]>=np.percentile(b[:,1],q))&(b[:,1]<=np.percentile(b[:,1],q+5))],axis=0).astype(int).tolist() for q in [30,50,75,80,85]])
