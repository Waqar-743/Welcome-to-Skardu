"""Run on Colab after city, roads and plots. Dress open parcels without
altering the surveyed map. One placement list, plus ground wear around Yadgar.
"""
from collections import Counter
import json
from math import atan2, sin, cos
from pathlib import Path
import struct
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt


game = Path(__file__).resolve().parents[3] / "game"
data = game / "world_data"
out = game / "world"
read = lambda path: json.loads(path.read_text(encoding="utf-8"))
marks = {m["id"]: np.array([m["x"], m["z"]]) for m in read(data/"world.json")["landmarks"]}
chowk = marks["yadgar_chowk"]
graph = read(data/"roads_graph.json")
nodes = np.array(graph["nodes"])[:, [0, 2]]
heights = np.frombuffer(zlib.decompress((data/"height.bin").read_bytes()), "<f4").reshape(2049, 2049)
rng = np.random.default_rng(1736)


def ground(points):
    x, z = ((np.asarray(points)+8192)/8).T
    j, i = x.astype(int), z.astype(int)
    x, z = x-j, z-i
    a, b, c, d = heights[i,j], heights[i,j+1], heights[i+1,j], heights[i+1,j+1]
    return np.where(x+z < 1, a+(b-a)*x+(c-a)*z, d+(c-d)*(1-x)+(b-d)*(1-z))


# A 25 cm occupancy grid for the centre of town and the bazaar, with a
# smaller half-metre RGB texture of channels, paths and occlusion for the walk.
origin = chowk + [-1100, -830]
size = np.array([3200, 2500])
mask = Image.new("L", tuple(size*4))
draw = ImageDraw.Draw(mask)
pixel = lambda p: tuple(np.floor((p-origin)*4).astype(int))
mini = chowk + [-126, -166]
tex = lambda p: tuple(np.rint((p-mini)*2).astype(int))
layers = [Image.new("L", (1024,1024)) for _ in range(3)]
roads, paths, ao = map(ImageDraw.Draw, layers)


def reserve(p, r):
    draw.ellipse([pixel(p-r),pixel(p+r)],255)


def box(p, axis, across, w, d):
    u, v = axis*w*.5, across*d*.5
    return np.array([p+u+v,p-u+v,p-u-v,p+u-v])


for name, span in [("city_far",1024),("water",1024),("roads",512),("flora",256)]:
    raw = (data/f"{name}.bin").read_bytes()
    for k, (start, length, _) in read(data/f"{name}_index.json").items():
        lo = np.array(list(map(int,k.split(","))))*span-8192
        if name != "water" and ((lo > origin+size+75).any() or (lo+span < origin-75).any()):
            continue
        buf = zlib.decompress(raw[start:start+length])
        if name == "flora":
            n = sum(struct.unpack_from("<iii",buf))
            for t in np.frombuffer(buf,"<f4",n*16,20).reshape(-1,16):
                p = t[[3,11]]
                reserve(p, 1.)
                ao.ellipse([tex(p-1.2),tex(p+1.2)],146)
            continue
        n, ni = struct.unpack_from("<ii",buf)
        header = 12 if name == "roads" else 8
        pos = np.frombuffer(buf,"<f4",n*3,header).reshape(-1,3)[:,[0,2]]
        stride = 16 if name == "water" else 24
        idx = np.frombuffer(buf,"<i4",ni,header+n*stride).reshape(-1,3)
        faces = pos[idx]
        valid = (faces.max(1) >= origin).all(1) & (faces.min(1) <= origin+size).all(1)
        faces = faces[valid]
        for tri in np.rint((faces-origin)*4).astype(int).reshape(-1,6).tolist():
            draw.polygon(tri,255)
        if name != "water":
            target = ao if name == "city_far" else roads
            for tri in np.rint((faces-mini)*2).astype(int).reshape(-1,6).tolist():
                target.polygon(tri,255)

for m in read(game/"landmarks/clearings.json"):
    reserve(np.array([m["x"],m["z"]]),m["r"]+.35)
for key, pos in marks.items():
    reserve(pos, 5.)
    # Protect either orientation of the adjacent road at a junction.
    nearest = np.argmin(np.linalg.norm(nodes-pos,axis=1))
    for a,b,_ in graph["edges"]:
        if nearest not in (a,b):
            continue
        v = nodes[b if a==nearest else a]-nodes[nearest]
        v /= max(.001,np.linalg.norm(v))
        side = np.array([-v[1],v[0]])
        for _,_,steps in read(game/"missions/journeys.json"):
            for step in steps:
                if step[1] == key and step[0] in ("talk","deliver","collect"):
                    reserve(nodes[nearest]+side*3.5+v*(step[4] if len(step)>4 else 0),3.2)
        for offset in {"yadgar_chowk":[14], "skardu_bazaar":[-12,30]}.get(key,[0]):
            reserve(nodes[nearest]+v*offset+side*4.2,3.5)

plots = read(game/"props/street/plots.json")
street = read(data/"city_market.json")
for kind,x,y,z,yaw in plots["props"] + sum(street.values(), []):
    p = np.array([x,z])
    reserve(p, {"lorry":4.7,"sedan":3.2,"suv":3.3,"van":3.3,"bike_still":1.85,
                "handcart":2.,"fruit_canopy":2.3}.get(kind,1.28))
    if kind in ("lorry","van","sedan","suv"):
        u = np.array([cos(yaw),-sin(yaw)])
        v = np.array([sin(yaw), cos(yaw)])
        for side in [-.76,.76]:
            paths.line([tex(p+side*u-v*4),tex(p+side*u+v*4)],206,2)
for kind,x,y,z,yaw in plots["plots"]:
    w,d = {"court":(10.3,5.),"orchard":(9.2,5.45),"garden":(5.6,3.8),"timber":(3.9,2.3)}[kind]
    p = np.array([x,z])
    u = np.array([cos(yaw),-sin(yaw)])
    v = np.array([sin(yaw),cos(yaw)])
    corners = box(p,u,v,w,d)
    draw.polygon([pixel(q) for q in corners],255)
    ao.line([tex(q) for q in corners[:2]],225,2)
    if kind == "court":
        paths.line([tex(p+v*1.8),tex(p+v*5.4+.48*u),tex(p+v*9)],235,4)

sites = []
for a,b,w in graph["edges"]:
    if w < 4.2:
        continue
    line = nodes[b]-nodes[a]
    length = np.linalg.norm(line)
    if length < 1.:
        continue
    for k in range(int(length/4)+1):
        p = nodes[a]+line*((k+.5)/(int(length/4)+1))
        if (p < origin+30).any() or (p > origin+size-30).any():
            continue
        priority = np.linalg.norm(p-chowk-[75,20]) < 152 or np.linalg.norm(p-marks["skardu_bazaar"]) < 86
        if not priority and rng.random() > .25:
            continue
        for side in (-1,1):
            sites.append((p,line/length*side,w*.5,priority))
rng.shuffle(sites)
sites.sort(key=lambda row:not row[-1])
layouts = []
sizes = {"wall":(5.75,.85), "bricks":(2.1,1.46), "timber":(3.9,2.1),
         "sand":(3.6,2.95), "rubble":(2.65,1.47), "beds":(4.8,3.2), "stones":(1.35,.86)}
active = {}
counts = Counter()
for q,axis,curb,priority in sites:
    normal = np.array([-axis[1],axis[0]])
    options = list(sizes)
    rng.shuffle(options)
    if priority:
        options.sort(key=lambda k:k=="stones")
    for i,kind in enumerate(options[:6 if priority else 2]):
        wide,deep = sizes[kind]
        placed = False
        for extra in ([3.6,6.7,10.3,14.8,2.] if priority else [5.2,9.5]):
            p = q+normal*(curb+deep/2+extra)
            cell = tuple(np.floor(p/12).astype(int))
            if any(np.linalg.norm(p-other)<(10.5 if name==kind else 3.35)
                   for x in range(cell[0]-1,cell[0]+2) for z in range(cell[1]-1,cell[1]+2)
                   for name,other in active.get((x,z),[])):
                continue
            corners = box(p,axis,normal,wide+.95,deep+.95)
            pix = [pixel(c) for c in corners]
            lo,hi = np.min(pix,0),np.max(pix,0)+1
            patch = mask.crop((*lo,*hi))
            if patch.getbbox():
                from PIL import ImageChops
                test = Image.new("L", tuple(hi-lo))
                ImageDraw.Draw(test).polygon([tuple(v-lo) for v in pix],255)
                if ImageChops.multiply(patch,test).getbbox():
                    continue
            if np.ptp(ground(corners)) > (.42 if kind in ("wall","sand","beds") else .24):
                continue
            draw.polygon(pix,255)
            active.setdefault(cell,[]).append((kind,p))
            layouts.append([kind,round(float(p[0]),2),round(float(p[1]),2),round(atan2(*(-normal)),4)])
            counts[priority,kind] += 1
            if priority:
                ao.polygon([tex(t) for t in box(p,axis,normal,wide,deep)],180)
                if kind in ("timber","bricks","sand","beds"):
                    for side in ([-.74,.74] if kind != "beds" else [0.]):
                        paths.line([tex(q+axis*(side+1.7)),tex((p+q)*.5+axis*(side+.4)),tex(p+axis*side)],185,2)
            placed = True
            break
        if placed:
            break
print("Yards",len(layouts),counts)
(out/"yards.json").write_text(json.dumps(layouts,separators=(",",":"))+"\n")
edge = np.exp(-distance_transform_edt(np.array(layers[0]) == 0)*.39)
wear = gaussian_filter(np.asarray(layers[1],float),.86)
shadow = gaussian_filter(np.asarray(layers[2],float),1.35)
Image.fromarray(np.stack([edge*255,wear,shadow],-1).astype(np.uint8)).save(out/"wear.png")
