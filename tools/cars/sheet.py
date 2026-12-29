"""Private review images only. Reference photos stay outside game/."""
from PIL import Image,ImageDraw
from pathlib import Path
import zipfile
photos=Path('/content/photos')
shots=Path('/content/review')
zipfile.ZipFile('/content/photos.zip').extractall(photos)
def sheet(filename,files,w,h,cols):
    out=Image.new("RGB",(cols*w,((len(files)+cols-1)//cols)*h),"#191b1c")
    for i,f in enumerate(files):
        if not f.exists():continue
        im=Image.open(f).convert("RGB")
        if f.stem=="ref2-0":im=im.crop((0,0,im.width,im.height//2))
        im.thumbnail((w,h))
        x,y=i%cols*w,i//cols*h
        out.paste(im,(x+(w-im.width)//2,y+(h-im.height)//2))
        ImageDraw.Draw(out).text((x+3,y+3),f.stem,fill="white",stroke_width=2,stroke_fill="black")
    out.save(shots/filename,quality=92)
names=['jeep','wagon','pickup','compact']
def still(name,j):return shots/f"{name}{j}.jpg"
if list(photos.glob("*.jpg")): sheet("refs.jpg",sorted(photos.glob("*.jpg")),320,192,4)
sheet("cars.jpg",[still(name,j) for name in names for j in [1,5,2]],542,305,3)
sheet("cabs.jpg",[still("jeep",j) for j in [0,3,4]],832,468,1)
sheet("motion.jpg",[shots/f"{name}.jpg" for name in ['dust','slide','rain','snow','chase','ghost']],694,390,2)
for name,refs in zip(names,[["5-1","0-6","0-8"],["1-8","6-11","1-2"],["2-4","2-0","2-9"],["3-3","6-8","4-1"]]):
    sheet(name+"-compare.jpg",[f for j,ref in zip([1,5,2],refs) for f in (still(name,j),photos/f"ref{ref}.jpg")],780,439,2)
