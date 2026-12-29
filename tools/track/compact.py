"""Run once on the original Baltistan data. Writes an overlay archive."""
from pathlib import Path
from PIL import Image
import numpy as np
import json, zipfile, io
from scipy.spatial import cKDTree

W = Path("game/world_data")
track = np.array(json.loads((W/"rally.json").read_text())["points"])[:,[0,2]]
out = zipfile.ZipFile("/content/overlay.zip","w")
for name, size, radius in [("roads",512,2150),("flora",256,1200)]:
    blob = (W/f"{name}.bin").read_bytes()
    data = bytearray()
    index = {}
    for key,(start,n,raw) in json.loads((W/f"{name}_index.json").read_text()).items():
        corner = np.array(key.split(","),int)*size-8192
        if np.min(np.linalg.norm(track-np.clip(track,corner,corner+size),axis=1)) < radius:
            index[key] = [len(data),n,raw]
            data.extend(blob[start:start+n])
    out.writestr(str(W/f"{name}.bin"),data)
    out.writestr(str(W/f"{name}_index.json"),json.dumps(index))
def save(im,path,fmt="PNG"):
    b = io.BytesIO()
    im.save(b,fmt,quality=94)
    out.writestr(str(path),b.getvalue())
save(Image.open(W/"ground_color.png").convert("RGB"),W/"ground_color.webp","WEBP")
for channel in ["color","normal"]:
    path = Path(f"game/materials/scan_{channel}.png")
    src = Image.open(path)
    w = src.width
    assert src.height == w*16
    dst = Image.new("RGB",(512,4096))
    for j,i in enumerate([0,1,2,3,4,5,7,12]):
        dst.paste(src.crop((0,i*w,w,(i+1)*w)).resize((512,512),Image.Resampling.LANCZOS),(0,j*512))
    save(dst,path)
# Seamless fine grain, drying silt fissures and aeolian ripple slopes.
rng = np.random.default_rng(17)
y,x = np.mgrid[:1024,:1024]/1024
dist,_ = cKDTree(rng.random((550,2)),boxsize=1).query(np.stack((x+.002*np.sin(125*y),y+.002*np.sin(98*x)),2),k=2)
phase = 2*np.pi*(x*18+y*5)+2*np.sin(6*np.pi*y)+np.sin(12*np.pi*(x+y))
save(Image.fromarray(np.uint8(255*np.clip(np.stack((rng.normal(.5,.21,x.shape),
    (dist[:,:,1]-dist[:,:,0])*380,.5+.34*np.sin(phase)+.15*np.sin(2*phase)),2),0,1))),W/"drift.png")
out.close()
