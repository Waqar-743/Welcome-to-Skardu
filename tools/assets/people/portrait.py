"""Reproject just the head of the CC0 MakeHuman system diffuse maps.
Build in the neutral rest pose so that grooming follows all morphs.
"""
from zipfile import ZipFile
from io import BytesIO
import numpy as np
from PIL import Image
import cv2
from scipy.ndimage import distance_transform_edt, gaussian_filter
from textiles import bell

SIZE = 672

def project(points):
    # Position in mm. Use most texels on the face and wrap the temples,
    # then meet at the nape. Keep the seam outside the ears.
    x,y,z = points.T
    rear = 110 + 60*np.arctan2(z,np.abs(x))/(np.pi/2)
    wrap = np.clip((z+79)/52,0,1)
    side = np.abs(x)*(1-wrap) + rear*wrap
    return np.column_stack((.5+np.where(x<0,-1,1)*side/360, (1767-y)/346))

def reproject(v,tri,uv):
    # Rasterize a world-position and original UV buffer using the outer shell.
    pts = project(v)[tri]*SIZE-.5
    buf = np.zeros((SIZE,SIZE,5),np.float32)
    depth = np.full((SIZE,SIZE),-1.)
    for xy,p,t in zip(pts,v[tri],uv):
        if np.ptp(xy[:,0])>SIZE/3: continue
        x0,y0=np.maximum(np.floor(xy.min(0)).astype(int),0)
        x1,y1=np.minimum(np.ceil(xy.max(0)).astype(int)+1,SIZE)
        a,b=xy[1:]-xy[0]
        det=a[0]*b[1]-a[1]*b[0]
        if abs(det)<1e-6: continue
        y,x=np.mgrid[y0:y1,x0:x1]
        dx=x-xy[0,0];dy=y-xy[0,1]
        m=(dx*b[1]-dy*b[0])/det
        n=(dy*a[0]-dx*a[1])/det
        ok=(m>=0)&(n>=0)&(m+n<=1)
        x=x[ok];y=y[ok]
        sample=np.stack([1-m[ok]-n[ok],m[ok],n[ok]],1)@np.column_stack([p,t])
        r=sample[:,0]**2+(sample[:,2]+10)**2
        keep = r>depth[y,x]
        depth[y[keep],x[keep]]=r[keep]
        buf[y[keep],x[keep]]=sample[keep]
    near=distance_transform_edt(depth<0,return_distances=False,return_indices=True)
    return buf[tuple(near)].transpose(2,0,1)

def bake(out,v,tri,uv):
    x,y,z,u,w=reproject(v,tri,uv)
    faces=ZipFile('build/skins.zip')
    atlas=np.empty((SIZE*3,SIZE*3,3),np.uint8)
    relief=np.empty_like(atlas)
    def sat(t):return np.clip(t,0,1)
    def patch(cx,cy,rx,ry):return bell((abs(x)-cx)/rx)*bell((y-cy)/ry)
    def put(rgb,mask):
        a=sat(mask)[...,None]
        skin[:]=skin*(1-a)+np.array(rgb)*a
    for style,name in enumerate(SKINS):
        rng=np.random.default_rng(style+194)
        path=next(f for f in faces.namelist() if f.endswith('/'+name+'.png'))
        im=np.array(Image.open(BytesIO(faces.read(path))).convert('RGB'))
        skin=cv2.remap(im,u*im.shape[1]-.5,w*im.shape[0]-.5,cv2.INTER_CUBIC).astype('float32')
        cheek=(patch(35,1590,13,11)>.48)&(z<-70)
        skin *= np.array([181,128,99])/np.maximum(40,skin[cheek].mean(0))
        skin += (skin-cv2.GaussianBlur(skin,(0,0),2))*.35
        # Occlusion under the chin, ears, lid creases and nostrils.
        a=abs(x)
        noise=rng.normal(size=x.shape)
        grain=gaussian_filter(noise,(2.3,.42))
        front=sat((-z-41)/24)
        elder=style in (1,8)
        woman=style in (5,6,8)
        eye=(a-33)/14
        occlusion=.24*patch(34,1624,22,11)+.19*patch(0,1570,17,5)+.16*patch(0,1532,18,5)
        skin *= (1-occlusion*front-.24*bell((y-1480)/38)-.17*patch(79,1595,9,33))[...,None]
        put([76,39,31],.67*patch(9,1574,4,2)*front)
        # Neutralise the sloping lip line in the source photo. Reproject
        # a centred cupid's bow, with a soft crease at each commissure.
        lip=sat((29-a)/9)*sat((11-abs(y-1549))/5)*front
        skin[:]=skin*(1-.48*lip[...,None])+skin[:,::-1]*(.48*lip[...,None])
        arch=y-1548.6+.002*a*a-.39*np.sin(.28*a)
        put([148,77,65],.57*patch(0,1549,23,7)*front)
        put([209,131,108],.28*bell((arch+3.2)/1.66)*lip)
        put([63,32,25],bell(arch/1.18)*sat((26-a)/5)*front*.75)
        put([201,95,75],.17*patch(45,1596,21,16)*front)
        if elder:
            for line in range(3):
                fold=(a-18+(y-1578)*.48-line*2.)
                skin *= (1-.14*bell(fold/1.4)*bell((y-1557)/24)*front)[...,None]
                outer=y-1617+(a-43)*(.27*line-.16)+line*2
                skin *= (1-.19*bell(outer/1.1)*bell((a-50)/8)*front)[...,None]
            for k in range(4):
                line=y-1651-6*k-1.4*np.sin(.13*x+k*.43)
                skin *= (1-.22*bell(line/.85)*bell(x/38)*front)[...,None]
        hair = np.array([43,33,29] if not elder else [107,98,91])
        # Directional streaks and broken edges keep the beard translucent
        # near the cheeks. Recess the hairline behind both ear helices.
        fibers = np.clip(1+grain*.91+noise*.14,.42,1.75)[...,None]
        edge=1680-.21*a-1.25*np.maximum(a-41,0)+6*np.sin(.073*x+style)+grain*8
        edge-=sat((z+42)/46)*94
        edge=np.maximum(edge,1528-11*np.cos(x*.06))
        scalp=sat((y-edge)/5)*sat((81-a)/5)
        scalp=np.maximum(scalp,sat((z+8)/12)*sat((y-1531+grain*8)/11)*sat((80-a)/5))
        put(fibers*hair,scalp)
        brow=1636+2.25*np.cos(eye*1.64)-1.7*eye+style%3
        crease=np.clip(1.-eye**2,0,1)**.75
        for d,amp in [(8,.27),(-8,.18),(-12,.12 if elder else .047)]:
            curve=1622+eye+np.sign(d)*(abs(d)-3+3*crease)
            put([93,54,42],amp*sat((1.38-abs(eye))*3)*front*bell((y-curve)/1.25))
        tuft=gaussian_filter(noise,(.8,1.82))
        put(np.array([49,34,29])*(1+tuft[...,None]*.7),bell((y-brow+tuft*1.4)/(2.5 if woman else 3.55))*sat((1.63-abs(eye))*3)*front*1.14)
        if style<5:
            boundary=[1533,1545,1529,1537,1542][style]+.68*np.maximum(a-19,0)+.006*a*a+grain*12
            beard=sat((boundary+9-y)/26)*sat((y-1486+grain*8)/29)*sat((81-a)/15)
            beard=beard*beard*(3-2*beard)
            moustache=bell((y-1563+.32*a+grain*2)/6.6)*sat((29-a)/6)
            density=sat((beard+moustache)*(1.07+grain*.95))*sat((-z-13+grain*9)/43)
            put(fibers*hair,density*[.76,.97,.31,.88,.96][style])
        skin+=noise[...,None]*2.6
        # Fade to a common sample on either side of the nape.
        back=sat((abs(np.arange(SIZE)-SIZE/2)-276)/23)[None,:]
        put([149,100,76],back)
        put(fibers*hair,back*sat((y-1535+grain*5)/7))
        luma=skin.mean(2)
        dy,dx=np.gradient((luma-gaussian_filter(luma,4))*.005+noise*.016)
        gloss=.62+.06*noise-.12*patch(0,1589,17,23)-.16*patch(0,1549,22,9)
        sl=np.s_[style//3*SIZE:(style//3+1)*SIZE,style%3*SIZE:(style%3+1)*SIZE]
        atlas[sl]=np.clip(skin,0,255)
        relief[sl]=255*sat(np.stack([.5-.5*dx,.5+.5*dy,gloss],2))
    Image.fromarray(atlas).save(out/'portrait.webp',quality=94)
    Image.fromarray(relief).resize((1008,1008),Image.Resampling.LANCZOS).save(out/'complexion.webp',quality=92)

SKINS = [
    'young_lightskinned_male_diffuse3', 'old_lightskinned_male_diffuse2',
    'middleage_lightskinned_male_diffuse', 'young_lightskinned_male_diffuse2',
    'middleage_lightskinned_male_diffuse2', 'middleage_lightskinned_female_diffuse2',
    'young_lightskinned_female_diffuse3', 'young_lightskinned_male_diffuse',
    'old_lightskinned_female_diffuse2',
]
