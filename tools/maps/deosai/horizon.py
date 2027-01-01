"""True bearings and apparent heights on a distance-compressed outer ring."""
from frame import *
import zlib,struct
from PIL import Image

# Start just under the square edge. Keep the first 12 km full-size, then
# project to fit the game's 40 km far plane. Concentrate samples to WNW.
sx,sz = local(summit)
bearing = np.arctan2(sx,-sz)%(2*np.pi)
d0 = np.hypot(sx,sz)
# 624 columns, 75 rows, under the original triangle budget. Around the
# summit tighten the spacing radially as well as in bearing, avoiding
# elongated triangular faces and an artificially flattened skyline.
a = np.r_[np.linspace(0,bearing-.24,396,endpoint=False),
          np.linspace(bearing-.24,bearing+.24,164,endpoint=False),
          np.linspace(bearing+.24,2*np.pi,64,endpoint=False)]
east,south = np.sin(a),-np.cos(a)
edge = 8192/np.maximum(abs(east),abs(south))
dist = np.geomspace(edge-240,71000,75)
focus=ease((.24-abs(a-bearing))/.12)
tight = np.concatenate([np.geomspace(edge-240,51000,39),
                        np.linspace(np.full_like(a,51000),d0,23)[1:],
                        np.linspace(np.full_like(a,d0),71000,15)[1:]])
dist += (tight-dist)*focus
x,z = dist*east,dist*south
h = dem(CX+x,CY-z)-BASE
# The 30 m DSM summit is a little below the surveyed peak. Pin its sample.
ix = np.unravel_index(((x-sx)**2+(z-sz)**2).argmin(),x.shape)
print('summit',ix,h[ix]+BASE)
h[ix] = 8126-BASE
h[0] -= 260
h[1] -= 90
h -= dist**2/12742000
ray = np.stack([x,h,z],-1)
norm = np.cross(np.gradient(ray,axis=0),np.gradient(ray,axis=1))
norm /= np.maximum(1e-5,np.linalg.norm(norm,axis=2))[...,None]
norm *= np.where(norm[:,:,1:2]<0,-1.,1.)
snow = ease((h-650-(1-norm[...,1])*580)/640)
colour = np.array([.48,.46,.433,1]) + snow[...,None]*[.47,.5,.55,0]
# Reproject about the lake to minimise parallax across the circuit.
eye = np.array([XC,53,ZC])
d = np.maximum(0,np.linalg.norm(ray-eye,axis=2)-12000)
scale = (12000+d/(1+d/36000))/(12000+d)
pos = eye+(ray-eye)*scale[...,None]
raw = bytearray()
for piece in range(12):
    columns = np.where(np.floor(a*6/np.pi)==piece)[0]
    columns = np.r_[columns,(columns[-1]+1)%len(a)]
    w = len(columns)
    u = np.arange(pos.shape[0]*w).reshape(-1,w)[:-1,:-1].ravel()
    tri = np.column_stack([u,u+w,u+1,u+1,u+w,u+w+1]).astype('<i4')
    raw.extend(struct.pack('<ii',w*len(pos),tri.size))
    for attr in (pos,norm,colour):
        raw.extend(attr[:,columns].astype('<f4').tobytes())
    raw.extend(tri.tobytes())
(OUT/'horizon.bin').write_bytes(struct.pack('<i',len(raw))+zlib.compress(raw,7))
# Analytic first-pass reflection for the initial data drop. Replace by the rendered cube.
for mode,sky,low in [('clear',[47,91,154],[179,207,227]),('rain',[79,92,112],[163,177,187]),('snow',[126,142,159],[197,208,217])]:
    if (OUT/f'panorama_{mode}.webp').exists():
        continue
    rgb = np.linspace(sky,low,256)[:,None,:]+np.zeros((1,1024,3))
    Image.fromarray(np.uint8(np.vstack([rgb,rgb[::-1]*.6]))).save(OUT/f'panorama_{mode}.webp')
