"""Run on Colab after roads and city. Bake the exclusion bitset and continuous
left-lane curves. No JSON traversal or physics queries in the frame loop."""
from pathlib import Path
import json, zlib, struct, sys
import numpy as np
from scipy.ndimage import binary_dilation
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw

root = Path("game/world_data")
mask = Image.new("L", (4096,4096))
draw = ImageDraw.Draw(mask)
samples = []
for name in ("city_far","water","roads"):
    packed = (root / (name+".bin")).read_bytes()
    for start,size,_ in json.load(open(root/(name+"_index.json"))).values():
        raw = zlib.decompress(packed[start:start+size])
        n,ni = struct.unpack_from("<ii",raw)
        header = 12 if name=="roads" else 8
        p = np.frombuffer(raw,"<f4",3*n,header).reshape(n,3)
        stride = 16 if name=="water" else 24
        idx = np.frombuffer(raw,"<i4",ni,header+n*stride).reshape(-1,3)
        pixel = ((p[:,[0,2]]+8192)/4).astype(int)
        for tri in pixel[idx].reshape(-1,6).tolist():
            draw.polygon(tri,255)
        if name!="roads" or "--mask-only" in sys.argv: continue
        uv=np.frombuffer(raw,"<f4",2*n,header+12*n).reshape(n,2)
        color=np.frombuffer(raw,"u1",4*n,header+20*n).reshape(n,4)
        # Every ribbon segment has two rows of either three or five vertices.
        # The new kerb, drain and pavement strips can also contain U=0.
        # Their width byte is zero, unlike the carriageway and legacy roads.
        centers=np.flatnonzero((uv[:,0]==0)&(color[:,0]!=240)&(color[:,1]>0)).reshape(-1,2)
        for a,b in centers:
            if b-a not in (3,5): continue
            width=abs(uv[a-(b-a)//2,0])*2
            if width<4.4 or width>10: continue
            q0,q1=p[a],p[b]
            bridge=color[a,2]!=0 or color[b,2]!=0
            for t in (0,.25,.5,.75,1):
                x,y,z=q0+(q1-q0)*t
                samples.append((x,z,width,y if bridge else -999))

clear=Path("game/landmarks/clearings.json")
for q in json.loads(clear.read_text()) if clear.exists() else []:
    x,z,r=(q["x"]+8192)/4,(q["z"]+8192)/4,q["r"]/4
    draw.ellipse((x-r,z-r,x+r,z+r),255)
draw.rectangle((1387,1788,1423,1811),255)
blocked=binary_dilation(np.asarray(mask),np.ones((3,3)))
bits=np.packbits(blocked,bitorder="little")
Path("game/props/nature/exclude.bin").write_bytes(zlib.compress(bits.tobytes(),9))
print("mask",blocked.sum(),"road samples",len(samples),flush=True)
if "--mask-only" in sys.argv:
    sys.exit(0)

# One anchor per directed graph edge. The incoming/outgoing tangents at a
# shared anchor match exactly. Prefer the straightest continuation on ties.
graph=json.load(open(root/"roads_graph.json"))
nodes=np.asarray(graph["nodes"])[:,[0,2]]
edges={}
for a,b,w in graph["edges"]:
    if w>=4.4 and np.linalg.norm(nodes[a]-nodes[b])>1.5:
        edges[a,b]=edges[b,a]=w
pairs=list(edges)
ab=np.asarray(pairs)
delta=nodes[ab[:,1]]-nodes[ab[:,0]]
length=np.linalg.norm(delta,axis=1)
direction=delta/length[:,None]
width=np.array(list(edges.values()))
left=np.column_stack((direction[:,1],-direction[:,0]))
mid=nodes[ab].mean(axis=1)+left*np.minimum(width*.243,1.95)[:,None]
handle=direction*(length*.36)[:,None]
adj={}
for i,(a,b) in enumerate(pairs): adj.setdefault(a,[]).append(i)
options=[]
for i,(a,b) in enumerate(pairs):
    for j in adj.get(b,[]):
        dot=direction[i]@direction[j]
        if dot>-.28 and pairs[j][1]!=a:
            options.append((i,j,dot))
u,v,dot=np.array(options).T
u,v=u.astype(int),v.astype(int)
s=np.array(samples)
tree=cKDTree(s[:,:2])
def check(points):
    dist,ids=tree.query(points,k=8)
    return np.max(.5*s[ids,2]-dist,axis=1)
ok=np.ones(len(u),bool)
for t in np.linspace(0,1,13):
    q=mid[u]*(1-t)**3+3*(mid[u]+handle[u])*t*(1-t)**2+3*(mid[v]-handle[v])*t*t*(1-t)+mid[v]*t**3
    # The raster mesh is finer than the graph. Require both the actual
    # carriageway and a graph corridor, including the inside of a bend.
    def clearance(ids):
        delta=q-nodes[ab[ids,0]]
        along=np.clip((delta*direction[ids]).sum(axis=1),0,length[ids])
        return width[ids]*.5-np.linalg.norm(delta-along[:,None]*direction[ids],axis=1)
    ok &= (check(q)>.92) & (np.maximum(clearance(u),clearance(v))>.84)
print("legal curves",ok.sum(),len(ok),flush=True)
next_id=np.full(len(mid),-1)
turn=np.zeros(len(mid))
score=dot-.075*abs(width[u]-width[v])
# Prefer a road which continues for at least 300 m over a nearby cul-de-sac.
remaining=np.zeros(len(mid))
for _ in range(45):
    best=np.full(len(mid),-1e5)
    costs=score+np.minimum(remaining[v],300)*.012
    np.maximum.at(best,u[ok],costs[ok])
    use=ok & (costs==best[u])
    next_id[u[use]]=v[use]
    turn[u[use]]=dot[use]
    remaining=np.where(next_id<0,0,length*.5+length[next_id]*.5+remaining[next_id])
    remaining=remaining.clip(0,600)
truck_range=np.zeros(len(mid))
for _ in range(40):
    truck_range=np.where((next_id<0)|(width<6),0,length+truck_range[next_id]).clip(0,600)
deck=s[tree.query(mid)[1],3]
speed=np.clip(11.2-10*np.sqrt(np.maximum(0,1-turn)),3.1,11.2)
for _ in range(5):
    speed=np.minimum(speed,np.sqrt(speed[next_id]**2+5*length))
# A 64x64 index enables constant-time random access to nearby spawns.
tile=((mid+8192)//256).astype(int)
key=tile[:,0]+64*tile[:,1]
order=np.argsort(key,kind="stable")
remap=np.argsort(order)
indices=np.searchsorted(key[order],np.arange(4097)).astype("<i4")
records=np.column_stack((mid,handle,np.where(next_id<0,-1,remap[next_id]),width,speed,deck,remaining,truck_range,ab))[order]
with open("game/props/traffic/lanes.bin","wb") as f:
    f.write(indices.tobytes())
    f.write(records.astype("<f4").tobytes())
print("edges",len(order),"eligible",sum(remaining>150),"lorry",sum(truck_range>150))
for town in json.load(open(root/"world.json"))["landmarks"][:5]:
    close=np.linalg.norm(mid-[town["x"],town["z"]],axis=1)<190
    print(town["id"],sum(close&(remaining>150)),sum(close&(truck_range>150)))
