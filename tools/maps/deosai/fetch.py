"""Run first on Colab after pip install rasterio pyproj shapely."""
from concurrent.futures import ThreadPoolExecutor
import requests
from pathlib import Path

cache = Path('/content/land')
cache.mkdir(exist_ok=True)
def fetch(name, url, **kw):
    if not (cache/name).exists():
        r = requests.get(url, timeout=120, **kw)
        r.raise_for_status()
        (cache/name).write_bytes(r.content)

def dsm(pair):
    y,x=pair
    tag=f'Copernicus_DSM_COG_10_N{y}_00_E{x:03}_00_DEM'
    fetch(f'{y}{x:03}.tif',f'https://copernicus-dem-30m.s3.amazonaws.com/{tag}/{tag}.tif')

with ThreadPoolExecutor(4) as pool:
    list(pool.map(dsm,[(y,x) for y in [34,35] for x in [74,75]]))

import sys
if '--dem-only' in sys.argv:
    raise SystemExit(0)

bbox='(34.9,75.1,35.12,75.7)'
q=''.join([s+bbox+';' for s in ['way["natural"="water"]','way["highway"]','way["waterway"]','nwr["name"~"Pani|Sheosar",i]']])
fetch('osm.json','https://overpass.kumi.systems/api/interpreter',
      params={'data':'[out:json][timeout:45];('+q+');out geom;'})
fetch('scenes','https://earth-search.aws.element84.com/v1/search',
      params={'collections':'sentinel-2-c1-l2a','bbox':'75.21,34.97,75.31,35.03',
              'datetime':'2025-07-01T00:00:00Z/2025-08-31T23:59:59Z','limit':100})
