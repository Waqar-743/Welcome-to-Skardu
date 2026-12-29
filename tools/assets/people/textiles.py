"""Parametric tailor's patterns, in metres. Bake the same relief used by the
mesh into the tangent-normal and cavity atlases, with finer stitched details."""
from math import tau
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

def bell(t):
    return np.exp(-t*t)

def sculpt(tile,u,y):
    # u wraps from the back seam, y is height above ground.
    a = tau*(u-.5)
    h = 0.
    if tile == 0: # kameez
        # Folds fall from the side vents and the waist. Leave the flat
        # panels between them in the light, especially across the back.
        h = .003*np.sin(4*a+3*y+.75*np.sin(2*a))*bell((y-.67)/.34)
        for angle,slope,level,width in [(-2.45,.93,.66,.19),(2.22,-.6,.82,.24),
                                       (-1.22,-.64,.79,.17),(.86,.8,.56,.2)]:
            d=(a-angle-slope*(y-level))/width
            h+=.005*(bell(d)-.69*bell(d-1.56))*bell((y-level)/.23)
        rows = [(.553,.012,.004),(.89,.024,.006),(.967,.021,.008),(1.026,.011,.005),(1.138,.019,.006),(1.32,.022,.004)]
    elif tile == 1: # gathered shalwar
        h = .0038*np.cos(4*a+6*y+.74*np.cos(2*a+11*y))*bell((y-.32)/.25)
        rows = [(.11,.008,.004),(.132,.011,.008),(.176,.017,.011),(.237,.02,.009),(.33,.024,.008),(.409,.019,.012),(.46,.015,.009),(.521,.022,.01),(.62,.022,.006)]
    elif tile == 2: # elbow compression and cuff
        h = (.003*np.cos(7*a+5*y)+.002*np.sin(11*a-8*y))
        rows = [(.875,.009,.006),(.918,.016,.006),(.993,.018,.006),(1.042,.012,.009),(1.08,.013,.009),(1.125,.017,.01),(1.177,.022,.007),(1.25,.019,.004),(1.34,.02,.004)]
    elif tile == 3: # waistcoat
        # Diagonal tension lines converge at the cinch. Twin darts above it
        # take up excess material between the shoulder blades and waist.
        h = .0025*np.sin(8*a+3*y)+.002*np.sin(15*a-4*y)
        h += .008*bell((abs(a)-.48-.75*(y-1.09))/.12)*bell((y-1.25)/.16)
        fold=(y-1.08-.105*abs(a))/.022
        h += .013*(bell(fold)-.67*bell(fold-1.3))*bell(a/1.15)
        rows = [(1.04,.018,.005),(1.092,.014,.004),(1.16,.025,.006),(1.245,.018,.003),(1.37,.03,.004)]
    elif tile == 4: # fulled felt
        h = .0012*np.cos(11*a+42*y)+.0008*np.sin(18*a-19*y)
        rows = [(1.674,.002,.002),(1.693,.003,.002),(1.715,.005,.002)]
    else: # chador
        h = .005*np.cos(9*a-3*y)+.004*np.sin(14*a+5*y)
        rows = [(1.24,.025,.006),(1.39,.022,.006),(1.48,.016,.007),(1.544,.012,.005)]
    for i,(center,width,amp) in enumerate(rows):
        distance = (y-center)/width - 1.74*np.sin(2*a+i*2.24)-.52*np.cos(4*a-.71*i)
        if tile==1:
            amp*=.33 if .18<center<.45 else .58
        elif tile==0:
            amp*=.65
        h += amp*(bell(distance)-.72*bell(distance-1.22))*(.65+.35*np.sin(3*a+4*i))
    return h

spans=[(.50,1.46,1.31),(.075,.94,.605),(.79,1.435,.389),(.946,1.452,1.11),(1.65,1.76,.61),(1.02,1.77,1.)]

def uv(tile,u,y):
    lo,hi,_=spans[tile]
    return ((tile%3+.035+.93*u)/3,(tile//3+.035+.93*(hi-y)/(hi-lo))/2)

def bake(out):
    rng=np.random.default_rng(127)
    y,x=np.mgrid[:1024,:1024]
    rgb=np.zeros((1024,1024,3))
    ao=np.zeros_like(x,dtype=float)
    for tile,(lo,hi,width) in enumerate(spans):
        mask=(x*3//1024==tile%3)&(y//512==tile//3)
        box=np.s_[tile//3*512:tile//3*512+512, np.where(mask)[1].min():np.where(mask)[1].max()+1]
        u=(3*x[box]/1024-tile%3-.035)/.93
        v=hi-(hi-lo)*(y[box]%512/512-.035)/.93
        h=sculpt(tile,u,v)
        seams=np.zeros_like(h)
        for cut in [[.522,.534],[.094,.103],[.805,.856,.865],[.969,.98],[1.683], [1.05]][tile]:
            seams+=bell((v-cut)/.0028)
        if tile in (0,1,2,3):
            seams+=bell((u-.257)*width/.003)+bell((u-.743)*width/.003)
        if tile==3:
            seams+=bell((u-.5)*width/.0028)
            seams+=bell((abs(u-.5)-.107+.065*(v-1.16))*width/.003)*bell((v-1.17)/.21)
            seams+=bell((v-1.336-.026*np.cos(tau*u))/.003)*bell((u-.5)/.237)
            h+=.004*bell((v-1.329-.026*np.cos(tau*u))/.006)*bell((u-.5)/.23)
            seams+=bell(np.minimum(abs(u-.013),abs(u-.987))*width/.004)
            pocket=abs(abs(u-.5)-.393)*width
            seams+=bell((v-1.12-.15*pocket)/.004)*np.clip((.064-pocket)*500,0,1)
        h+=.0017*seams
        # The valley-to-local-mean distance approximates short range occlusion.
        cavity=np.maximum(0,gaussian_filter(h,8)-h)
        shadow=np.exp(-cavity*(43 if tile in (0,1) else 74))
        if tile==0:
            shadow*=1-.36*bell((v-.963)/.021)
        if tile==3:
            shadow*=1-.34*bell((v-1.064-.018*((u-.5)/.126)**2)/.017)*bell(((u-.5)/.137)**4)
        ao[box]=np.clip(shadow*(.97-.28*seams+.023*rng.normal(size=h.shape)),.32,1)
        dy,dx=np.gradient(h,(hi-lo)/476,width/317)
        n=np.stack([-dx,dy,np.ones_like(h)],axis=-1)
        rgb[box]=n/np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray((127.5+127.5*rgb).astype('uint8')).save(out/'folds.webp',quality=96)
    Image.fromarray((255*ao).astype('uint8')).save(out/'shade.webp',quality=90)
    a,b=np.mgrid[:256,:256]*tau/256
    thread=np.sin(68*a+.34*np.sin(8*b))*np.sin(76*b+.34*np.sin(8*a))
    nap=rng.normal(size=a.shape)
    wool=gaussian_filter(nap,1.5,mode='wrap')
    twill=.13*thread+.12*nap+.52*wool
    dy,dx=np.gradient(twill)
    weave=np.stack([.5-dx,.5+dy,.52+.64*wool+.11*thread],axis=-1)
    Image.fromarray((255*np.clip(weave,0,1)).astype('uint8')).save(out/'linen.webp',quality=96)
