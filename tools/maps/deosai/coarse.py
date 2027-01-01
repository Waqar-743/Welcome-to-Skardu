"""8 m DEM, optical lake boundary, land classes and map colour."""
from frame import *
from PIL import Image,ImageDraw
import zlib

def center(a):
    return .25*(a[1:,1:]+a[:-1,:-1]+a[:-1,1:]+a[1:,:-1])

g = np.arange(-8192,8193,8)
h = nd.gaussian_filter(dem(CX+g,CY-g[:,None]),1.1)-BASE
red,green,blue,nir,swir = [np.load(CACHE/f'B{b}.npy') for b in ('04','03','02','08','11')]
veg = ease(((nir-red)/(nir+red)-.13)/.43)
mndwi = (green-swir)/(green+swir)
# Exclude snow and shaded rock. Select the water component containing the surveyed interior.
labels,_ = nd.label(((mndwi>.04)|(swir<660))&(nir<880)&(red<700))
i,j = int((ZC+8192)/8),int((XC+8192)/8)
assert labels[i,j] != 0
lake_mask = nd.binary_fill_holes(labels==labels[i,j])
print('lake ha',lake_mask.sum()*.0064,'UTM offset to centroid',8*(np.array(nd.center_of_mass(lake_mask))-[i,j]))
assert 105 < lake_mask.sum()*.0064 < 170
water = nd.zoom(lake_mask.astype('f'),2049/2048,order=1)>.45
shore = nd.gaussian_filter((nd.distance_transform_edt(~water)-nd.distance_transform_edt(water)).astype('f')*8,1.04)
level = round(float(np.median(h[shore<-100]))*32)/32
h += (np.where(shore<0,level+np.maximum(-7,shore*.115),np.maximum(h,level+shore*.048))-h)*(1-ease((shore-14)/32))
h = (np.round(h*8)/8).astype('<f4')
print('lake level',level,'range',h.min(),h.max())
np.save(CACHE/'shore.npy',shore)
np.save(CACHE/'level.npy',level)
(OUT/'height.bin').write_bytes(zlib.compress(h.tobytes(),7))
dz,dx=np.gradient(h,8)
norm=np.sqrt(1+dx*dx+dz*dz)
slope = center(np.hypot(dx,dz))
vis = np.zeros_like(h)
for a in np.arange(12)*np.pi/6:
    top=np.zeros_like(h)
    for d in [2,6,16,42,115]:
        di,dj=np.rint([d*np.sin(a),d*np.cos(a)]).astype(int)
        rows,cols=[np.clip(np.arange(2049)+v,0,2048) for v in (di,dj)]
        np.maximum(top,(h[np.ix_(rows,cols)]-h)/(8*d),out=top)
    vis+=1-top/np.sqrt(1+top**2)
terrain = np.stack([center(.5-.5*dx/norm),center(.5-.5*dz/norm),center(vis)/12,np.ones_like(veg)*.004],-1)
terrain = terrain.reshape(1024,2,1024,2,4).mean((1,3))
Image.fromarray(np.uint8(np.clip(terrain*255+.5,0,255))).save(OUT/'terrain_data.png')
rock=ease((slope-.14)/.32)*(1-veg*.85)
peat=ease((veg-.6)/.4)*ease((.13-slope)/.12)*.52
splat = np.stack([veg,peat,rock,lake_mask],-1)
np.save(CACHE/'cover.npy',splat)
rgb = np.stack([red,green,blue],-1)
rgb = np.clip(rgb/3900,0,1)**.50*.91+.045
# Cool the shadowed scree. Keep the measured grass pattern and luminance.
lum = rgb.mean(-1,keepdims=True)
turf = np.array([.69,.62,.35])+veg[...,None]*[-.25,-.105,-.115]
rgb += (turf*(.52+lum)-rgb)*veg[...,None]*.66
rgb += (lum-rgb)*rock[...,None]*.45
rgb[lake_mask] = [.17,.33,.39]
im = Image.fromarray(np.uint8(np.clip(rgb*255,0,255)))
draw=ImageDraw.Draw(im,'RGBA')
for tags,line in osm():
    if 'highway' in tags and tags['highway'] in ('primary','track','unclassified'):
        path = [(float(x),float(z)) for x,z in ((local(line)+8192)/8)]
        draw.line(path,fill=(165,152,126,131),width=1)
im.save(OUT/'ground_color.webp',quality=91)
for kind in ['flora','roads']:
    (OUT/f'{kind}.bin').write_bytes(b'')
    (OUT/f'{kind}_index.json').write_text('{}')
world=dict(size=16384,cell=8,n=2049,base=BASE,origin_utm=[CX,CY],origin_lonlat=lonlat(CX,CY),
           landmarks=[dict(id='sheosar',name='Sheosar Lake',name_ur='شیوسر جھیل',kind='lake',
                           lat=34.99139,lon=75.23667,x=XC,y=level,z=ZC)])
(OUT/'world.json').write_text(json.dumps(world,indent=2))
