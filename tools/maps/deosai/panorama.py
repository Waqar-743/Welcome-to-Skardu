"""Stitch six 90 degree views. Each face uses the camera's local right and up."""
import numpy as np
from PIL import Image
from zipfile import ZipFile
import io
h,w = 1024,2048
v,u = np.mgrid[:h,:w]
a,b = ((u+.5)/w-.5)*2*np.pi,(.5-(v+.5)/h)*np.pi
d = np.stack((np.cos(a)*np.cos(b),np.sin(b),np.sin(a)*np.cos(b)),2).astype("f")
with ZipFile("/content/pano.zip","w") as z:
    for mode in ["clear","rain","snow"]:
        img = np.zeros((h,w,3),np.uint8)
        for i,forward in enumerate(np.eye(3)[[0,0,2,2,1,1]]*np.array([1,-1]*3)[:,None]):
            up = [0,0,1] if i>=4 else [0,1,0]
            right = np.cross(forward,up)
            depth = d@forward
            mask = depth>=np.abs(d).max(2)
            face = np.array(Image.open(f"/content/{mode}{i}.png").convert("RGB"))
            n = len(face)
            assert n==face.shape[1]
            def coord(axis):
                return np.clip((.5*n*(1+d[mask]@axis/depth[mask])).astype(int),0,n-1)
            img[mask] = face[coord(-np.array(up)),coord(right)]
        data = io.BytesIO()
        Image.fromarray(img).save(data,"WEBP",quality=90)
        z.writestr(f"game/maps/deosai/panorama_{mode}.webp",data.getvalue())
