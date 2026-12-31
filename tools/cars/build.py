"""Run on sar-cars with Blender's bpy and Pillow. Output is baked by pack.gd."""
import bpy, bmesh, random, struct
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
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
# Material tags in unused V. U stays free for the cockpit pivots.
PAINT,STEEL,ZINC,CHROME,RUBBER,TRIM,CLOTH,HEAD,RED,AMBER,TREAD,RIM,LINER,REVERSE=range(1,15)
RIM_COLOR,HEAD_COLOR,LINING="79756e","9aa4a6","17181a"
material={
    "b48347":PAINT,"ded5bd":PAINT,"496878":PAINT,"7a8966":PAINT,
    K:STEEL,"343333":STEEL,W:ZINC,S:CHROME,"929fa4":CHROME,
    "292827":RUBBER,"282628":RUBBER,"242324":RUBBER,D:TRIM,
    "484440":CLOTH,"48515a":CLOTH,"c45832":CLOTH,"423833":CLOTH,
    HEAD_COLOR:HEAD,"f60907":RED,O:AMBER,"33302b":TREAD,RIM_COLOR:RIM,
    LINING:LINER,L:REVERSE,
}
tags=[]
primitive,primitive_box=part,box
def part(c,v,f):
    primitive(c,v,f)
    if material.get(c)==PAINT:
        # The depth of the basecoat should not jump at each tessellation.
        for color in colors[-len(v):]:
            color[:3]=[min(.7,(k/255)**2.2) for k in bytes.fromhex(c)]
    tags.extend([material.get(c,0)]*len(v))

# A fixed bevel width keeps long, thin pressed parts seated on the skin.
def box(c,x,y,z,w,h,l,b=0,rot=0):
    u,t,v=w/2,h/2,l/2
    b=min(b,u*.75,v*.75,t*.75,.012 if material.get(c)==PAINT else .036)
    if b<.005 or (b<=.009 and material.get(c)!=PAINT and max(w,h,l)<.12):
        primitive_box(c,x,y,z,w,h,l,0,rot)
        return
    mat=Matrix.Rotation(rot,3,"X")
    pts=[(-u+b,-v),(-u,-v+b),(-u,v-b),(-u+b,v),
         (u-b,v),(u,v-b),(u,-v+b),(u-b,-v)]
    rings=[[V((x,y,z))+mat@V((i,dy,j)) for i,j in pts] for dy in [-t+b,t-b]]
    # Four corners on each flat end and eight around the rolled shoulder.
    # Avoid tiny faces where adjacent bevels meet.
    ends=[[V((x,y,z))+mat@V((i,dy,j)) for i,j in
           [(-u+b,-v+b),(-u+b,v-b),(u-b,v-b),(u-b,-v+b)]] for dy in [-t,t]]
    quads=[(i,(i+1)%8,8+(i+1)%8,8+i) for i in range(8)]
    for offset,cap in [(0,16),(8,20)]:
        quads.append(tuple(range(cap,cap+4)))
        for i in range(4):
            k=offset+2*i
            quads.extend([(cap+i,k,k+1),(cap+i,k+1,offset+(2*i+2)%8,cap+(i+1)%4)])
    part(c,rings[0]+rings[1]+ends[0]+ends[1],quads)
# Decals occupy the upper half. The lower half is an isotropic dirt tile.
rng=np.random.default_rng(17)
grain=np.full((1024,1024),211.)
for n,a in [(12,9),(60,15),(256,17),(1024,10)]:
    grain+=np.asarray(Image.fromarray(rng.normal(0,a,(n,n)).astype("f")).resize((1024,1024)))
im=Image.fromarray(grain.clip(0,255).astype("uint8")).convert("RGB")
# Below the crew plate, R holds soil, G is chipped enamel, B is fine lacquer.
# A neutral guard around each chip survives JPEG and trilinear filtering.
tile=np.array(im)
tile[756:,:,1]=218
tile[756:,:,2]=rng.normal(178,18,(268,1024)).clip(0,255)
for x,y in rng.integers((4,765),(1018,1006),size=(950,2)):
    width=int(rng.integers(1,5))
    tile[y-1:y+2,x-1:x+width+1,1]=147
    tile[y,x:x+width,1]=26
    tile[y+1,x:x+max(1,width-2),1]=58
im=Image.fromarray(tile)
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
def crew_name(p,dx,h,rake=0):
    sticker(p,dx,(0,h,h*rake),(1,641,767,735))
def line(c,points,r=.006,n=5):
    for a,b in zip(points,points[1:]): tube(c,a,b,r,n)
def panel(c,sections):
    n=len(sections[0])
    part(c,sum(sections,[]),[(a+i,a+i+1,a+n+i+1,a+n+i) for a in range(0,n*(len(sections)-1),n) for i in range(n-1)])
def plate(c,pts):part(c,pts,[tuple(range(len(pts)))])
wheel_occluder=None
def bake_occlusion(m,name):
    """Cosine-weighted hemisphere visibility with a short contact falloff."""
    global wheel_occluder
    points=[v.co.copy() for v in m.vertices]
    polys=[tuple(p.vertices) for p in m.polygons if p.material_index!=2
           and uv.get(p.vertices[0],(.5,.82))[1]>.64]
    if name=="tyre":
        wheel_occluder=(points.copy(),polys.copy())
    elif name in ("jeep","pickup","wagon","compact"):
        scale=1.106 if a>1.4 else 1.
        for sx in [-1,1]:
            for sy in [-1,1]:
                offset=len(points)
                points.extend(V((sx*(w+v.x*scale),sy*a+v.y*scale,.39*scale+v.z*scale))
                              for v in wheel_occluder[0])
                polys.extend(tuple(i+offset for i in face) for face in wheel_occluder[1])
    tree=BVHTree.FromPolygons(points,polys)
    count=48
    rays=[V((cos(i*2.39996)*sqrt(t),sin(i*2.39996)*sqrt(t),sqrt(1-t)))
          for i in range(count) for t in [(i+.5)/count]]
    rgba=m.color_attributes["tint"].data
    for i,v in enumerate(m.vertices):
        n=v.normal
        if n.length_squared<.01: continue
        orient=n.to_track_quat("Z","Y")
        origin=v.co+n*.003
        occupied=0.
        for ray in rays:
            distance=tree.ray_cast(origin,orient@ray,.48)[3]
            if distance is not None:
                occupied+=(1-distance/.48)**2
        rgba[i].color[3]=max(.16,1.-1.33*occupied/count)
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
        u.data[l.index].uv=uv.get(i,(.5,1.+tags[i]))
    for f,k in zip(m.polygons,metal): f.material_index=k
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    for f in bm.faces: f.smooth=True
    for e in bm.edges: e.smooth=e.calc_face_angle(pi)<.87
    bm.to_mesh(m)
    m.update()
    bm.free()
    bake_occlusion(m,name)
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
            if name in ("jeep","wagon","compact","pickup"):
                assert len(m.loop_triangles)<=(2800 if level else 20000)
            if name=="tyre": assert len(m.loop_triangles)<=(550 if level else 2100)
            if name.startswith("cabin_"):
                assert len(m.loop_triangles)<=(2860 if level else 9000)
            for glass in [False,True]:
                data=bytearray()
                for tri in m.loop_triangles:
                    if (tri.material_index==2)!=glass:continue
                    # Simplifying the mesh can collapse a face to a line.
                    if tri.area<1e-9:continue
                    for l in reversed(tri.loops):
                        n=m.corner_normals[l].vector
                        if n.length_squared<.5:n=tri.normal
                        nx,nz,ny=n
                        assert .98<nx*nx+ny*ny+nz*nz<1.02,(name,level,l)
                        i=m.loops[l].vertex_index
                        x,z,y=m.vertices[i].co
                        c=m.color_attributes["tint"].data[i].color
                        data.extend(struct.pack('<12f',x,y,-z,nx,ny,-nz,*c,*m.uv_layers[0].data[l].uv))
                dest.write(struct.pack('<i',len(data))+data)
    for lst in (verts,faces,colors,metal,uv,tags):lst.clear()
exec(Path("tools/cars/chassis.py").read_text(encoding="utf-8-sig"))
exec(Path("tools/cars/body.py").read_text(encoding="utf-8-sig"))
exec(Path("tools/cars/cabin.py").read_text(encoding="utf-8-sig"))
# Restore the livery mask after generating the instrument atlas.
exec(Path("tools/cars/livery.py").read_text(encoding="utf-8-sig"))
