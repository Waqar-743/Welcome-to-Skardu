"""Package full size in-game camera stills from survey.sh on Colab."""
from pathlib import Path
from zipfile import ZipFile
import sys

from PIL import Image
import numpy as np

root = Path('/content')
if sys.argv[1]=='compare':
    for img in sorted((root/'before').glob('*.jpg')):
        before = np.asarray(Image.open(img)).astype('f')
        after = np.asarray(Image.open(root/sys.argv[2]/img.name)).astype('f')
        d = abs(after-before)
        print(img.name,'mean absolute per channel',np.round(d.mean(),4),'different > 3',np.round((d>3).mean(),5))
    for name in ['after', 'match', 'final']:
        path = root/name/'log'
        if not path.exists():
            continue
        rows = [line.strip().split() for line in path.read_text().splitlines() if line.startswith('SHOT ')][:12]
        stats = np.array([list(map(float,row[-5::2])) for row in rows])
        print(name,'frames',len(stats),'mean draws / triangles / frame ms',stats.mean(axis=0),'medians',np.median(stats,axis=0))
    sys.exit()

with ZipFile('/content/photos.zip','w') as z:
    for pair in sys.argv[1:]:
        id,folder,number = pair.split(':')
        path = next((root/folder).glob(number+'_*webp'))
        card = id in ('sarfaranga','deosai')
        where = 'ui/maps' if card else 'maps/deosai'
        out = root/(id+'.webp')
        im = Image.open(path)
        if card:
            im = im.resize((1120,630), Image.Resampling.LANCZOS)
        im.save(out,quality=92,method=6)
        name = f'game/{where}/{id}.webp'
        z.write(out,name)
        config = """[remap]
importer="texture"
type="CompressedTexture2D"

[params]
compress/mode=1
compress/lossy_quality=0.92
mipmaps/generate=false
detect_3d/compress_to=0
"""
        z.writestr(name+'.import',config)
        print(name,im.size,out.stat().st_size,path.name)
