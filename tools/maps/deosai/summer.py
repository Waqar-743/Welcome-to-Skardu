"""Sentinel-2 L2A C1. Mask clouds, shadows, cirrus and their immediate margins."""
from frame import *
from concurrent.futures import ThreadPoolExecutor
from rasterio.enums import Resampling
from rasterio.windows import from_bounds
import os,time
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN='EMPTY_DIR',GDAL_HTTP_MAX_RETRY='4',
                  GDAL_HTTP_RETRY_DELAY='2',GDAL_CACHEMAX='96')
scenes = ['S2B_T43SEU_20250705T054201_L2A','S2C_T43SEU_20250829T054807_L2A',
          'S2A_T43SEU_20250821T054245_L2A','S2C_T43SEU_20250822T055800_L2A']
bands = ['B04','B03','B02','B08','B11','SCL']
def read(pair):
    scene,band=pair
    name=CACHE/f'{scene}_{band}.npy'
    if not name.exists():
        url=('https://e84-earth-search-sentinel-data.s3.us-west-2.amazonaws.com/'
             f'sentinel-2-c1-l2a/43/S/EU/2025/{int(scene.split("_")[2][4:6])}/{scene}/{band}.tif')
        for retry in range(4):
            try:
                with rasterio.open(url) as ds:
                    w=from_bounds(CX-8192,CY-8192,CX+8192,CY+8192,ds.transform)
                    a=ds.read(1,window=w,out_shape=(2048,2048),boundless=True,fill_value=0,
                              resampling=Resampling.nearest if band=='SCL' else Resampling.bilinear)
                np.save(name,a)
                break
            except Exception:
                if retry==3: raise
                time.sleep(2)
    return np.load(name)

with ThreadPoolExecutor(4) as pool:
    bands_by_date=list(pool.map(read,[(s,b) for s in scenes for b in bands]))
a=np.array(bands_by_date).reshape(len(scenes),len(bands),2048,2048)
ok=~nd.maximum_filter(np.isin(a[:,-1],[0,1,3,8,9,10]),(1,9,9))
print('clear per date',ok.mean((1,2)), 'no clear', (~ok.any(0)).mean())
assert ok.any(0).mean() > .998
bad=~ok.any(0)
if bad.any():
    nearest=nd.distance_transform_edt(bad,return_distances=False,return_indices=True)
for j,b in enumerate(bands[:-1]):
    values=np.where(ok,a[:,j].astype('f')-1000,np.nan)
    composite=np.nanmedian(values,axis=0)
    if bad.any(): composite[bad]=composite[tuple(nearest[:,bad])]
    print(b,np.percentile(composite,[1,50,99]))
    np.save(CACHE/f'{b}.npy',np.maximum(composite,1))
