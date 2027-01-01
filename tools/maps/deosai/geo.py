"""UTM metre frame. Sample Copernicus DSM with its point-centred grid."""
from pathlib import Path
import json
import numpy as np
import rasterio
from pyproj import Transformer
from scipy import ndimage as nd
from functools import lru_cache

CACHE = Path('/content/land')
OUT = Path(__file__).resolve().parents[3] / 'game/maps/deosai'
OUT.mkdir(exist_ok=True, parents=True)
to_utm = Transformer.from_crs(4326, 32643, always_xy=True).transform
lonlat = Transformer.from_crs(32643, 4326, always_xy=True).transform
summit = to_utm(74.589243, 35.238512)
lake = to_utm(75.23667, 34.99139)

@lru_cache(None)
def tile(y, x):
    with rasterio.open(CACHE / f'{y}{x:03}.tif') as ds:
        return ds.read(1), ~ds.transform

@lru_cache(None)
def joined():
    return np.vstack((tile(35,75)[0],tile(34,75)[0][:1]))

def dem(e, n):
    e,n = np.broadcast_arrays(e,n)
    h = np.empty_like(e,dtype='f')
    for start in range(0,len(e),256):
        area = slice(start, start+256)
        x,y = lonlat(e[area],n[area])
        for i in range(int(y.min()),int(y.max())+1):
            for j in range(int(x.min()),int(x.max())+1):
                a,t = tile(i,j)
                # The first row south of a latitude boundary belongs to the
                # southern tile. Include it in the northern interpolation.
                if i==35 and j==75:
                    a = joined()
                m = (x>=j)&(x<j+1)&(y>=i)&(y<i+1)
                col,row = t*(x[m],y[m])
                h[area][m] = nd.map_coordinates(a,[row-.5,col-.5],order=1,mode='nearest')
    return h

def sight(e,n,eye,peak=summit,altitude=8126):
    # Include Earth curvature, omit atmospheric refraction.
    dx,dy = peak[0]-e,peak[1]-n
    d = np.hypot(dx,dy)
    r = np.arange(20,d-120,20)
    h = dem(e+dx*r/d,n+dy*r/d)
    def angle(s,z):
        return np.degrees(np.arctan2(z-eye-s**2/12742000,s))
    return np.round([np.degrees(np.arctan2(dx,dy))%360,d/1000,angle(d,altitude),
                     angle(r,h).max(),angle(r,h)[r<d-5000].max()],3)

def osm():
    for el in json.loads((CACHE/'osm.json').read_text())['elements']:
        if el['type']=='way' and el.get('geometry'):
            yield el['tags'], np.array(to_utm(*zip(*[(p['lon'],p['lat']) for p in el['geometry']]))).T

if __name__=='__main__':
    from shapely.geometry import Polygon,LineString,box
    import matplotlib.pyplot as plt
    for name, (e,n) in [('East Sheosar',np.add(lake,[1160,400])),
                        ('Kala Pani',to_utm(75.33203,35.00376)),('Bara Pani',to_utm(75.41430,35.01886))]:
        land = box(e-1536,n-1536,e+1536,n+1536)
        g = np.arange(-1536,1537,16)
        h = dem(e+g,n-g[:,None])
        slope = np.hypot(*np.gradient(h,16))
        water = road = river = 0
        for t,p in osm():
            if t.get('natural')=='water' and len(p)>3:
                water += land.intersection(Polygon(p).buffer(0)).area
            if 'highway' in t:
                road += land.intersection(LineString(p)).length
            if 'waterway' in t:
                river += land.intersection(LineString(p)).length
        print(name,e,n,lonlat(e,n),'relief',h.min(),h.max(),'water ha',water/1e4,'road',road,'river',river,
              'gentle ha gross',(slope<.15).mean()*9.437*100,'summit',sight(e,n,h[96,96]+2))
    print('lake m',dem(*[np.array([v]) for v in lake]))
    e,n=lake
    g=np.arange(-1600,2850,10)
    h=dem(e+g,n+g[:,None])
    fig,ax=plt.subplots(figsize=(14,12))
    ax.contourf(g,g,h,levels=55,cmap='terrain')
    ax.clabel(ax.contour(g,g,h,levels=np.arange(4100,4500,10),colors='k',linewidths=.35),fontsize=8)
    for t,p in osm():
        x,y=(p-[e,n]).T
        if 'highway' in t: ax.plot(x,y,'r-',lw=1)
        elif 'waterway' in t: ax.plot(x,y,'c-')
        elif t.get('natural')=='water' and len(p)>3: ax.fill(x,y,color='#3378b4')
    ax.set(xticks=np.arange(-1500,2800,250),yticks=np.arange(-1500,2800,250),
           xlim=(-1200,2750),ylim=(-1450,2150),aspect=1)
    ax.grid(alpha=.4)
    plt.savefig(CACHE/'relief.jpg',bbox_inches='tight')
