"""Adapted from tools/track/bake_track.py for Deosai's 2 m turf and gravel surface."""
from hydro import *
from scipy.spatial import cKDTree
from PIL import Image,ImageDraw

CELL, SIZE=2,3072
H8=np.frombuffer(zlib.decompress((OUT/'height.bin').read_bytes()),'<f4').reshape(2049,2049)
gx, gz = np.meshgrid(X0 + np.arange(N) * CELL, Z0 + np.arange(N) * CELL)
u, v = (gx + 8192) / 8, (gz + 8192) / 8
smooth = nd.map_coordinates(H8.astype(np.float64), [v, u], order=3, mode="nearest").astype(np.float32)
# exactly the coarse triangles at the rim, so the two grids meet without a step
j, i = np.minimum(u.astype(int), 2047), np.minimum(v.astype(int), 2047); a, b = u - j, v - i
lo = H8[i, j] + (H8[i, j + 1] - H8[i, j]) * a + (H8[i + 1, j] - H8[i, j]) * b
hi = H8[i + 1, j + 1] + (H8[i + 1, j] - H8[i + 1, j + 1]) * (1 - a) + (H8[i, j + 1] - H8[i + 1, j + 1]) * (1 - b)
tri = np.where(a + b < 1, lo, hi)
rim = np.minimum.reduce([gx - X0, X0 + SIZE - gx, gz - Z0, Z0 + SIZE - gz]); k = np.clip(rim / 48, 0, 1); k = k * k * (3 - 2 * k)
rng = np.random.default_rng(75)
def noise(m): s = nd.gaussian_filter(rng.standard_normal((N, N)), m / CELL, mode="wrap"); return (s / s.std()).astype(np.float32)

shore=nd.map_coordinates(np.load(CACHE/'shore.npy'),[v,u],order=1)
lake_level=float(np.load(CACHE/'level.npy'))
cover=np.load(CACHE/'cover.npy')
grass=nd.map_coordinates(cover[...,0],[v-.5,u-.5],order=1)
wet=ease((grass-.36)/.65)*.56+.4*ease((54-shore)/48)
# Follow the nearest tangent. A finite query radius bounds build time.
prof,bank=road_profile()
dist,who=cKDTree(p).query(np.stack([gx,gz],-1),distance_upper_bound=72,workers=2)
who%=len(s)
dx,dz=gx-p[who,0],gz-p[who,1]
along=np.clip(dx*direction[who,0]+dz*direction[who,1],-1,1)
station=(2*who+along)%length
lat=np.clip(dx*side[who,0]+dz*side[who,1],-60,60)
# Keep the sign consistent inside and outside the loop, including the medial axis.
loop=Image.new('L',(N,N))
ImageDraw.Draw(loop).polygon(list(map(tuple,(p-[X0,Z0])/CELL)),fill=1)
lat=np.where(dist>40,np.where(np.asarray(loop),1,-1)*np.minimum(dist,60),lat)
al=abs(lat)
def follow(a):
    return nd.map_coordinates(a,[station/2],order=1,mode='grid-wrap')
hp,bk=follow(prof),follow(bank)
landing=np.zeros_like(al)
for c in jumps:
    landing=np.maximum(landing,zone(station,(c-36,c+108),25))
moraine=zone(station,rocks,40)*ease((48-al)/28)
peat=zone(station,mud,20)*ease((45-al)/32)
wet=np.maximum(wet,peat)
# Frost hummocks, shallow peat hollows and broken stone ribs. Sub-grid ruts
# are shaded by LOOK, the road mesh carries their broad depression.
frost=noise(2.2)
hollow=noise(8)
meadow=.045*frost+.19*hollow+.31*noise(18)-.21*wet*abs(hollow)
meadow+=moraine*(.14*frost+.34*hollow)
base=smooth+meadow*ease(shore/28)
rut=.019*np.exp(-((al-1.25)/.84)**2)
road=hp-bk*np.clip(lat,-7,7)-rut*(1-.7*landing)*ease(abs(bk)*22)
# Central paddock. Match the road across the complete apron and grid.
camp=np.maximum(abs(gx-p[0,0])-82,abs(gz-p[0,1])-39)
base+=(52-base)*(1-ease(camp/86))
outside=ease((-np.sign(lat)*follow(curvature)-.006)/.008)
recover=np.maximum(outside,landing)
blend=ease((al-6-6*recover)/(15+10*recover))
h=road+(base-road)*blend
# Clamp local cut and fill grades; preserve the lake bed and the grid boundary.
fixed = al < 6.0
# Keep a long cut from reading as a pair of parallel embankments.

limit=.31-.11*recover
step = CELL*(limit + (.598-limit)*ease((al-34)/15))
def envelope(seed):
    out = seed.copy()
    for view, cost in [(out,step), (out[::-1],step[::-1]), (out.T,step.T), (out.T[::-1],step.T[::-1])]:
        for j in range(1,N):
            row, prev, w = view[j], view[j-1], cost[j]
            np.minimum(row, prev+w, out=row)
            np.minimum(row[1:], prev[:-1]+1.414*w[1:], out=row[1:])
            np.minimum(row[:-1], prev[1:]+1.414*w[:-1], out=row[:-1])
    return out
upper = envelope(np.where(fixed,road,np.inf))
lower = -envelope(np.where(fixed,-road,np.inf))
h = np.clip(h,lower,upper)
# Cut and fill equally at sharp joins and remove spikes left by crossing
# the nearest-station boundary between two adjacent sections of the track.
h = .5*(envelope(h)-envelope(-h))
h = np.clip(h,lower,upper)

h+=(nd.gaussian_filter(h,1.0)-h)*ease((al-6)/5)*ease((54-al)/22)
h=smooth+(h-smooth)*ease(shore/18)
levels,layers=streams(gx,gz,h,lake_level,shore,station,lat)
# Coarse heights are exact multiples of 1/8. Their 2 m edge subdivisions
# remain exact at this precision too.
h=np.where(al<12,np.round(h*512)/512,np.round(h*128)/128)
h=(np.round((tri*(1-k)+h*k)*512)/512).astype('<f4')
assert (h[rim==0]==tri[rim==0]).all()
write_water(gx,gz,h,layers)
def visibility(h):
    # Same summer path as GameSky. March on the dominant grid axis,
    # interpolating the other axis. A distant blocker casts a softer shadow.
    ha = (DAY-12)*np.pi/12
    lat, decl = .6101, .30
    up = np.sin(lat)*np.sin(decl)+np.cos(lat)*np.cos(decl)*np.cos(ha)
    east = -np.cos(decl)*np.sin(ha)
    south = np.sin(lat)*np.cos(decl)*np.cos(ha)-np.cos(lat)*np.sin(decl)
    if up < .03:
        return np.ones_like(h)
    scale = max(abs(east),abs(south))
    shade = np.zeros_like(h)
    for m in range(1,int(270*scale/CELL)+1):
        x, z = m*east/scale, m*south/scale
        i, j = int(np.floor(z)), int(np.floor(x))
        a, b = z-i, x-j
        y0, y1 = max(0,-i), min(N,N-1-i)
        x0, x1 = max(0,-j), min(N,N-1-j)
        area = np.s_[y0:y1,x0:x1]
        def tap(r,c):
            return h[y0+i+r:y1+i+r,x0+j+c:x1+j+c]
        block = ((1-a)*(1-b)*tap(0,0) + a*(1-b)*tap(1,0)
                 + (1-a)*b*tap(0,1) + a*b*tap(1,1))
        d = m*CELL/scale
        occlusion = (block-h[area]-d*up-.12)/(.32+.027*d)
        np.maximum(shade[area],occlusion,out=shade[area])
    return 1-nd.gaussian_filter(ease(shade), 1.05/CELL)


sun=visibility(h)
dz,dx=np.gradient(h,CELL)
norm=np.sqrt(1+dx**2+dz**2)
phase=abs((station+25)%50-25)
kind=np.where(al<10,.02+.96*phase/25,np.clip(wet+.08*hollow,.015,1))
texture=np.stack([.5-.5*dx/norm,.5-.5*dz/norm,sun,kind],-1)
surf=np.uint8(np.clip(texture*255+.5,0,255))
Image.fromarray(surf).save(OUT/'rally_surface.png')
for name,a in [('rally_height',h),('rally_mask',np.stack([lat,levels],-1).astype('<f2')),('rally_sun',surf[...,2])]:
    (OUT/f'{name}.bin').write_bytes(zlib.compress(a.tobytes(),7))
def sample(a,xz):
    return nd.map_coordinates(a,[(xz[:,1]-Z0)/2,(xz[:,0]-X0)/2],order=1)
points=np.column_stack([p[:,0],sample(h,p),p[:,1]])
rally=dict(x0=X0,z0=Z0,size=3072,cell=2,n=N,length=length,step=2,half_width=3.5,
           checkpoints=list(range(0,length,540)),points=points.round(3).tolist(),
           curvature=curvature.round(6).tolist(),jumps=jumps,sand=[0]*len(p))
(OUT/'rally.json').write_text(json.dumps(rally,separators=(',',':')))
(OUT/'map.json').write_text(json.dumps(description(),indent=2))
# 8 m material masks and 4 m tyre classes aligned on pixel centres.
def window(size):
    return np.s_[(Z0+8192)//size:(Z0+11264)//size,(X0+8192)//size:(X0+11264)//size]
wet_ground=levels>h
b=cover[window(8)]
close=np.s_[2::4,2::4]
for channel,section in [(1,mud),(2,wash)]:
    strength=ease((23-al[close])/13)
    b[...,channel]+=(zone(station[close],section,14)-b[...,channel])*strength
b[...,3]=nd.maximum_filter(wet_ground,4)[close]
Image.fromarray(np.uint8(cover.reshape(1024,2,1024,2,4).mean((1,3))*254+.5)).save(OUT/'splat.png')
classes=np.where(cover[...,0]>.26,2,np.where(cover[...,2]>.47,4,1)).astype('u1')
classes=np.repeat(np.repeat(classes,2,0),2,1)
fine=classes[window(4)]
fine[al[1::2,1::2]<3.5]=6
fine[wet_ground[1::2,1::2]]=7
(OUT/'surface.bin').write_bytes(zlib.compress(classes.tobytes(),8))
image=np.asarray(Image.open(OUT/'ground_color.webp').crop((1376,384,1760,768)).resize((N,N))).astype(float)
image *= np.clip(.99-.9*dx-.74*dz,.55,1.3)[...,None]
image[al<4]=[248,177,58]
image[wet_ground]=[44,112,146]
im=Image.fromarray(np.uint8(np.clip(image,0,255)))
draw=ImageDraw.Draw(im)
for q in range(0,length,180):
    u,v=(p[q//2]-[X0,Z0])/2
    draw.text((u+4,v+3),str(q),fill='white',stroke_width=2,stroke_fill='black')
im.save(OUT/'map.jpg',quality=88)
print('bake',length,points[:,1].min(),points[:,1].max(),'slope',np.max(abs(np.gradient(points[:,1],2))))
print('shore min',sample(shore,p).min(),'sun shadow',(sun<.95).mean())
for c,water,d,w in crossings:
    print('ford',c,water-points[c//2,1])
print('max grade 0..6,6..18,18..32',*[np.hypot(dx,dz)[(al>=aa)&(al<bb)].max() for aa,bb in [(0,6),(6,18),(18,32)]])
