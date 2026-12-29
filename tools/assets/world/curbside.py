"""Dress the market walk from baked roads, terrain and building geometry.
Called by 05_city with the street furniture for this bake. Can also be
run by itself to add the market to legacy street.json.
"""
from collections import Counter
from pathlib import Path
import json
import math
import struct
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[3]
out = root / "game/world_data"
lm = {p["id"]: np.array([p["x"], p["z"]]) for p in json.loads((out/"world.json").read_text(encoding="utf8"))["landmarks"]}
town = np.array([lm["yadgar_chowk"],lm["skardu_bazaar"]])
origin = town.min(axis=0) - 380
end = town.max(axis=0) + 380
mask = Image.new("L",tuple(np.ceil((end-origin)*4).astype(int)))
draw = ImageDraw.Draw(mask)
rng = np.random.default_rng(372)
heights = np.frombuffer(zlib.decompress((out/"height.bin").read_bytes()),"<f4").reshape(2049,2049)

def ground(p):
    x,z = (p+8192)/8
    j,i = int(x),int(z)
    x,z = x-j,z-i
    a,b = heights[i,j:j+2]
    c,d = heights[i+1,j:j+2]
    return float(a+(b-a)*x+(c-a)*z if x+z<=1 else d+(c-d)*(1-x)+(b-d)*(1-z))

def pixel(p):
    return tuple(np.floor((p-origin)*4).astype(int))

def reserve(p,r):
    if np.any(p<origin) or np.any(p>end): return
    draw.ellipse([pixel(p-r),pixel(p+r)],255)

for name,size in [("city_far",1024),("roads",512),("water",1024),("flora",256)]:
    data=(out/f"{name}.bin").read_bytes()
    for cell,(start,n,_) in json.loads((out/f"{name}_index.json").read_text()).items():
        lo=np.array([int(i) for i in cell.split(",")])*size-8192
        if name!="water" and (np.any(lo>end+70) or np.any(lo+size<origin-70)): continue
        raw=zlib.decompress(data[start:start+n])
        if name=="flora":
            trees=sum(struct.unpack_from("<iii",raw))
            for t in np.frombuffer(raw,"<f4",trees*16,20).reshape(-1,16):
                reserve(t[[3,11]],.95)
            continue
        count,ni=struct.unpack_from("<ii",raw)
        offset=12 if name=="roads" else 8
        vertices=np.frombuffer(raw,"<f4",count*3,offset).reshape(-1,3)[:,[0,2]]
        stride=16 if name=="water" else 24
        idx=np.frombuffer(raw,"<i4",ni,offset+count*stride).reshape(-1,3)
        faces=vertices[idx]
        relevant=(faces.max(axis=1)>=origin).all(axis=1)&(faces.min(axis=1)<=end).all(axis=1)
        for face in np.rint((faces[relevant]-origin)*4).astype(int).reshape(-1,6).tolist():
            draw.polygon(face,255)
for item in json.loads((root / "game/landmarks/clearings.json").read_text()):
    reserve(np.array([item["x"],item["z"]]),item["r"])
plots_only = "--plots-only" in sys.argv
base = globals().get("street")
if plots_only:
    base = json.loads((out/"city_market.json").read_text())
if base is None:
    base = json.loads((out/"street.json").read_text())
for items in base.values():
    for name,x,y,z,yaw in items:
        reserve(np.array([x,z]),dict(lorry=4,sedan=2.7,van=2.8,bike_still=1.3).get(name,.97))

graph=json.loads((out/"roads_graph.json").read_text())
nodes=np.asarray(graph["nodes"])[:,[0,2]]
payload={}
placed=[]
units={"lorry":(4.05,1.46),"bike_still":(1.08,.64),"handcart":(1.22,1.06),
       "fruit_canopy":(1.61,1.24),"shawls":(1.55,.65),"crates":(.78,.81)}
# Distribute along the graph, reserving space for pedestrians at the kerb.
for k in (() if plots_only else rng.permutation(len(graph["edges"]))):
    a,b,width=graph["edges"][k]
    if width<4.25: continue
    u,v=nodes[a],nodes[b]
    mid=(u+v)*.5
    distance=np.linalg.norm(mid-town,axis=1).min()
    if distance>290 or np.linalg.norm(v-u)<3.: continue
    if placed and np.linalg.norm(np.asarray(placed)-mid,axis=1).min()<11: continue
    dir_=(v-u)/np.linalg.norm(v-u)
    for side in rng.permutation([-1,1]):
        normal=np.array([-dir_[1],dir_[0]])*side
        order = ["lorry","fruit_canopy","handcart","bike_still","crates"] if rng.random()<.14 else [
            str(rng.choice(["bike_still","fruit_canopy","handcart","shawls"])),"bike_still","crates"]
        done=False
        for kind in order:
            half,deep=units[kind]
            for extra in (1.45,2.35,3.8,5.6):
                p=mid+normal*(width*.5+deep+extra)
                corners=[p+dir_*x+normal*z for x,z in [(-half,-deep),(half,-deep),(half,deep),(-half,deep)]]
                pix=np.array([pixel(q) for q in corners])
                if mask.crop((*pix.min(axis=0),*pix.max(axis=0))).getbbox(): continue
                if np.ptp([ground(q) for q in corners])>(.24 if kind=="lorry" else .16): continue
                look=dir_*side if kind in ("lorry","bike_still","handcart") else -normal
                yaw=math.atan2(*look)+(.21*side if kind=="bike_still" else 0.)
                key="%d,%d"%tuple(((p+8192)//256).astype(int))
                payload.setdefault(key,[]).append([kind,round(float(p[0]),2),round(ground(p),2),round(float(p[1]),2),round(yaw,3)])
                reserve(p,half+.78)
                placed.append(mid)
                done=True
                break
            if done: break
        if done: break
print("Market additions",Counter(x[0] for values in payload.values() for x in values))
for key,items in base.items():
    payload.setdefault(key,[]).extend(items)
if not plots_only:
    (out/"city_market.json").write_text(json.dumps(payload,separators=(",",":")))

# The plot bake can be run against an existing city without rewriting it.
import runpy
layout = runpy.run_path(str(Path(__file__).with_name("plots.py")))["layout"]
layout(root, lm, graph, mask, pixel, ground)
