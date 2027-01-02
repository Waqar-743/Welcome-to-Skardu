"""Run with job.py, output to public/models/cars."""
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
rng=np.random.default_rng(17)
def noise(n,size):
    im=Image.fromarray(rng.integers(0,256,(n,n),dtype=np.uint8))
    return np.asarray(im.resize((size,size),Image.Resampling.BICUBIC),float)/255
colors='ffffff fff1cf 16293b 28282a bbc0ba 515960 d93221 f5faf2 ff9c24 343941 747043 84adc4 fffbe9 14212c ffffff 14161a f44924 29282a 465366 202020 dbac83 e3e9ec b30f0c dce3df fff8dc 837560 d7c9ad 26272a'.split()
base=Image.new('RGB',(2048,2048))
orm=Image.new('RGB',base.size,(255,210,0))
norm=Image.new('RGB',base.size,(128,128,255))
for i,col in enumerate(colors):
    n=256
    y,x=np.mgrid[:n,:n]
    fine=noise(n,n)-.5
    grain=noise(32,n)-.5
    ao=.86+.14*np.clip(np.minimum.reduce((x,y,n-x,n-y))/28,0,1)
    wear=.012*fine+.022*grain
    metal=i in [4,5,21,26]
    if i in [22,23,24,8]:wear+=.085*np.sin(x*.62)*np.sin(y*.34)
    if i in [9,18,25]:wear+=.052*(np.sin(x*1.91)+np.sin(y*1.82))
    if i==3:wear+=fine*.11+grain*.065
    if metal:wear+=rng.random((n,1))*.06
    c=np.array(list(bytes.fromhex(col)))
    rough=.29 if i in [0,1,2,14,22,23,24,8] else .19 if i==21 else .41 if metal else .83
    pos=((i%8)*n,(i//8)*n)
    def put(img,a):img.paste(Image.fromarray(np.clip(a,0,255).astype('uint8')),pos)
    put(base,(ao+wear)[:,:,None]*c)
    put(orm,np.stack([ao,rough+wear,0*ao+(.86 if metal else .22 if i in [0,1,2,14] else 0)],2)*255)
    gy,gx=np.gradient(wear*2)
    put(norm,np.stack([128+gx*127,128+gy*127,255+gx*0],2))
for im,name in [(base,'trim'),(orm,'orm'),(norm,'normal')]:im.save('out/'+name+'.webp',quality=89)
N=1024
dirt=Image.fromarray(np.clip(255*(.42*noise(11,N)+.29*noise(63,N)+.22*noise(350,N)+.22*noise(N,N)-.21),0,255).astype('uint8'))
draw=ImageDraw.Draw(dirt)
for i in range(2300):
    x,y=rng.integers(0,N,2); r=int(rng.pareto(2)*1.6)%12
    draw.ellipse((x-r,y-r,x+r,y+r),int(rng.integers(113,228)))
for i in range(125):
    x,y=rng.integers(0,N,2)
    draw.line((x,y,x+int(rng.integers(8,143)),y+int(rng.integers(-12,12))),247,1)
dirt.save('out/grime.webp',quality=86)
mask=Image.new('RGB',(1024,512),'#ff0000')
d=ImageDraw.Draw(mask)
d.polygon([(0,0),(1024,0),(1024,174),(762,194),(522,84),(358,84),(130,183),(0,183)],fill='#0000ff')
d.polygon([(0,205),(130,205),(358,106),(522,106),(762,216),(1024,196),(1024,243),(743,269),(516,149),(364,149),(137,245),(0,245)],fill='#00ff00')
for i in range(3):
    a=681+i*46;d.polygon([(a,277),(a+28,277),(a+113,512),(a+85,512)],fill='#00ff00')
mask.save('out/stripe.webp',lossless=True)
