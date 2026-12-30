"""Run on sar-cars with Blender's bpy and Pillow. Output is baked by pack.gd."""
import bpy, bmesh, random, struct
from mathutils import Vector as V, Matrix
from math import *
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
out=Path("game/vehicles")
random.seed(31)
r=random.uniform
verts,faces,colors,metal=[],[],[],[]
D,K,S,W,G,O,L="222326","393531","b8b9b3","99938a","545e64","de8828","ffe5ae"
src=Path("tools/assets/objects/models.py").read_text(encoding="utf-8-sig")
exec(src[src.index("def part("):src.index("def board(")])
# Decals occupy the upper half. The lower half is an isotropic dirt tile.
rng=np.random.default_rng(17)
grain=np.full((1024,1024),211.)
for n,a in [(12,9),(60,15),(256,17),(1024,10)]:
    grain+=np.asarray(Image.fromarray(rng.normal(0,a,(n,n)).astype("f")).resize((1024,1024)))
im=Image.fromarray(grain.clip(0,255).astype("uint8")).convert("RGB")
dr=ImageDraw.Draw(im)
def text(x,y,tx,sz,fill="white"):
    dr.text((x,y),tx,font=ImageFont.truetype("DejaVuSans-Bold.ttf",sz),fill=fill,anchor="mm")
for j,num in enumerate(["17","42","63","28"]):
    x=j*256
    dr.rectangle((x,0,x+255,255),"#171719")
    dr.rectangle((x+6,6,x+249,243),"#f2e9d1")
    dr.rectangle((x+6,6,x+249,52),"#873721")
    text(x+128,28,"SARFARANGA",26)
    text(x+128,136,num,164,"#191920")
    dr.rounded_rectangle((x+1,257,x+254,322),radius=6,outline="#281d14",width=4,fill="#ffdb85")
    text(x+128,286,"GB  5"+num,49,"#161922")
    dr.rectangle((x,328,x+255,381),"#383532")
    text(x+128,353,["LIGHTS","WIPER","FUEL","FAN"][j],38,"#ede8db")
for j in range(2):
    x=128+256*j
    dr.rectangle((x-128,384,x+127,639),"#15191b")
    for i in range(33):
        a=-2.28+4.56*i/32
        def pt(r):return x+r*sin(a),512-r*cos(a)
        ink="#e15536" if i>27 and not j else "#fbf6db"
        dr.line((pt(115),pt(95 if not i%4 else 107)),fill=ink,width=4 if not i%4 else 2)
        if i%4==0:text(*pt(76),str(i*5 if j else i//4),19,ink)
    text(x,558,["x1000","km/h"][j],18)
im.save(out/"wear.jpg",quality=97,subsampling=0)
uv={}
def sticker(p,dx,dy,rect):
    start=len(verts)
    coords=[(0,0),(1,0),(1,1),(0,1)]
    part("ffffff",[V(p)+V(dx)*(x-.5)+V(dy)*(.5-y) for x,y in coords],[(0,3,2,1)])
    for i,(x,y) in enumerate(coords):
        uv[start+i]=(rect[x*2]/1024,rect[1+y*2]/1024)
def decal(j,p,dx,h,plate=False):
    sticker(p,dx,(0,h,0),(j*256+1,257 if plate else 1,j*256+254,322 if plate else 249))
def line(c,points,r=.006,n=5):
    for a,b in zip(points,points[1:]): tube(c,a,b,r,n)
def panel(c,sections):
    n=len(sections[0])
    part(c,sum(sections,[]),[(a+i,a+i+1,a+n+i+1,a+n+i) for a in range(0,n*(len(sections)-1),n) for i in range(n-1)])
def plate(c,pts):part(c,pts,[tuple(range(len(pts)))])
def save(name,lod=2600):
    m=bpy.data.meshes.new(name)
    m.from_pydata(verts,[],faces)
    m.update()
    a=m.color_attributes.new(name="tint",type="FLOAT_COLOR",domain="POINT")
    for i,c in enumerate(colors): a.data[i].color=c
    u=m.uv_layers.new()
    for l in m.loops:
        i=l.vertex_index
        x,z,y=verts[i]
        u.data[l.index].uv=uv.get(i,(.5,.82))
    for f,k in zip(m.polygons,metal): f.material_index=k
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    for f in bm.faces: f.smooth=True
    for e in bm.edges: e.smooth=e.calc_face_angle(pi)<.87
    bm.to_mesh(m)
    m.update()
    bm.free()
    obj=bpy.data.objects.new(name,m)
    bpy.context.collection.objects.link(obj)
    with open('/content/'+name+'.dat','wb') as dest:
        for level in range(2):
            if level:
                mod=obj.modifiers.new("LOD","DECIMATE")
                mod.ratio=min(1.,lod/len(m.loop_triangles))
                m=obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
            m.calc_loop_triangles()
            print(name,level,len(m.loop_triangles))
            if name.startswith("cabin_"):
                assert len(m.loop_triangles)<=16000
            for glass in [False,True]:
                data=bytearray()
                for tri in m.loop_triangles:
                    if (tri.material_index==2)!=glass:continue

                    for l in reversed(tri.loops):
                        nx,nz,ny=m.corner_normals[l].vector
                        i=m.loops[l].vertex_index
                        x,z,y=m.vertices[i].co
                        c=m.color_attributes["tint"].data[i].color
                        data.extend(struct.pack('<12f',x,y,-z,nx,ny,-nz,*c,*m.uv_layers[0].data[l].uv))
                dest.write(struct.pack('<i',len(data))+data)
    for lst in (verts,faces,colors,metal,uv):lst.clear()
exec(Path("tools/cars/chassis.py").read_text(encoding="utf-8-sig"))
exec(Path("tools/cars/body.py").read_text(encoding="utf-8-sig"))
exec(Path("tools/cars/cabin.py").read_text(encoding="utf-8-sig"))
# Restore the livery mask after generating the instrument atlas.
exec(Path("tools/cars/livery.py").read_text(encoding="utf-8-sig"))
