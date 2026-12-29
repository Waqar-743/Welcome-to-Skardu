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
exec(src[src.index("def wheel("):src.index("wheel(0, 0, 0, True)")])
rng=np.random.default_rng(17)
grain=np.full((1024,1024),222.)
for n,a in [(8,12),(60,14),(256,9),(1024,12)]:
    grain+=np.asarray(Image.fromarray(rng.normal(0,a,(n,n)).astype('f')).resize((1024,1024)))
im=Image.fromarray(grain.clip(0,255).astype('uint8')).convert('RGB')
dr=ImageDraw.Draw(im)
for j,num in enumerate(["17","42","63","28"]):
    x=j*256
    dr.rectangle((x,0,x+255,249),"#171719")
    dr.rectangle((x+6,6,x+249,243),"#f2e9d1")
    dr.rectangle((x+6,6,x+249,52),"#8a3521")
    for y,tx,sz,col in [(29,"SARFARANGA",27,"white"),(140,num,146,"#191920"),(285,"GB  5"+num,49,"#202124")]:
        if y==285: dr.rectangle((x,255,x+255,319),"#ebd491")
        dr.text((x+128,y),tx,font=ImageFont.truetype("DejaVuSans-Bold.ttf",sz),fill=col,anchor="mm")
im.save(out/"wear.jpg",quality=93)
uv={}
def decal(j,p,dx,h,plate=False):
    start=len(verts)
    part("ffffff",[V(p)+V(dx)*x+V((0,h*y,0)) for x,y in [(-.5,.5),(.5,.5),(.5,-.5),(-.5,-.5)]],[(0,3,2,1)])
    for i,(x,y) in enumerate([(2,2),(253,2),(253,247),(2,247)]):
        uv[start+i]=((j*256+x)/1024,(255+y*.25 if plate else y)/1024)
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
        u.data[l.index].uv=uv.get(i,((x*.28+z*.13+.5)%1,.34+((y*.3+z*.075)% .65)))
    for f,k in zip(m.polygons,metal): f.material_index=k
    bm=bmesh.new()
    bm.from_mesh(m)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(m)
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
            for glass in [False,True]:
                data=bytearray()
                for tri in m.loop_triangles:
                    if (tri.material_index==2)!=glass:continue
                    nx,nz,ny=tri.normal
                    for l in reversed(tri.loops):
                        i=m.loops[l].vertex_index
                        x,z,y=m.vertices[i].co
                        c=m.color_attributes["tint"].data[i].color
                        data.extend(struct.pack('<12f',x,y,-z,nx,ny,-nz,*c,*m.uv_layers[0].data[l].uv))
                dest.write(struct.pack('<i',len(data))+data)
    for lst in (verts,faces,colors,metal,uv):lst.clear()
wheel(0,0,0)
save("tyre",460)
for j,(name,P,w,a,l) in enumerate([("jeep","c47a29",.78,1.18,2.),("wagon","ded5bd",.82,1.43,2.39),("pickup","496878",.81,1.54,2.58),("compact","7a8966",.69,1.08,1.77)]):
    jeep,pick=j==0,j==2
    end=1.08 if pick else l-.21
    front=-.65 if jeep else -.83
    top=front+(.09 if jeep else .36)
    height=1.93 if j==1 else 1.84
    # Sill trim, arch extensions, black window surrounds and a perforated skid guard.
    for side in [-1,1]:
        x=side*(w+.118)
        for d in [-1,1]:
            for i in range(-6,7):
                t=i*.223
                box("494339" if jeep else "534c42",side*(w+.154),.39+.475*cos(t),a*d+.475*sin(t),.09,.069,.11,0,t)
            box(D,x,.615,d*(a+l+.365)*.5,.021,.058,l-a-.53)
        for y,color,h in [(.6,D,.041),(.63,"bfa572",.02),(1.101,D,.016)]:
            box(color,x,y,0,.018,h,2*a-1.)
        if not jeep:
            for y in [1.192,height-.054]:
                box(D,side*(w+.018),y,(top+end)*.5,.042,.033,end-top)
            tube(D,(side*(w+.026),1.193,front),(side*(w+.026),height-.036,top),.022)
            box(D,side*(w+.033),1.512,.331,.025,.611,.121)
            box(P,side*(w+.04),1.512,.331,.024,.611,.048)
            for y in [.883,1.052]:
                box(D,side*.634,y,-l-.008,.345,.016,.021)
            for k in range(8):
                box(S,side*(.491+.039*k),.967,-l-.009,.006,.132,.008)
        else:
            box(O,side*.693,.768,-l+.047,.103,.063,.034,.012)
    box("777470",0,.404,-l+.119,.974,.207,.072,0,-.44)
    for k in range(6):box(D,(k-2.5)*.133,.387,-l+.064,.091,.044,.027)
    if pick:
        for side in [-1,1]:
            tube(K,(side*.482,.512,-l-.093),(side*.482,1.08,-l-.128),.042)
        tube(K,(-.485,1.08,-l-.128),(.485,1.08,-l-.128),.042)
        tube(K,(-.89,.628,-l-.084),(.89,.628,-l-.084),.037)
    box(D,0,.48,0,1.24,.27,l*2-.26,.07)
    for z1,z2 in [(-l+.14,-.54),(.54,l-.14)]:
        box(P,0,.90,(z1+z2)/2,2*w-.24,.55,z2-z1,.07)
    box(K,0,.722,0,2*w-.22,.22,1.22,.05)
    box(K,0,.902,0,.171,.17,1.13,.028)
    # Clear the upper cabin and leave a dark floor.
    box(K,0,1.177,.971,1.26,.008,.656)
    box(P,0,1.16,(front-l+.1)/2,w*1.87,.15,l+front-.1,.05,-.072)
    box(D,0,.898,-l+.107,2*w,.48,.09,.04)
    for i in range(9):
        if jeep: box(P,(i-4)*.09,.94,-l+.025,.054,.39,.07,.011)
        elif i<5: box(S,0,.8+i*.064,-l+.047,.87,.023,.044)
    for d in [-1,1]:
        box(K,0,.539,d*(l-.061),2*w+.26,.171,.177,.034)
        decal(j,(0,.535,d*(l+.035)),(.46*d,0,0),.112,True)
        for side in [-1,1]:
            x=w*side
            box(D,x,.354,d*a+.48,.29,.41,.041,0,-.12)
            box(P,x,.987,d*a,.29,.32,1.,.066)
            for k in range(-6,7):
                ang=k*.219
                box(K,side*(w+.046),.39+.461*cos(ang),d*a+.461*sin(ang),.241,.082,.11,0,ang)
            box(P,x,.798,d*(a+l+.34)/2,.228,.68,l-a-.54,.023)
    for side in [-1,1]:
        x=w*side
        box(P,x,.82,0,.222,.72,2*a-1.01,.045)
        box(D,x,.456,0,.33,.064,2*a-1.05,.02)
        box(P,x,1.124,0,.214,.131,2*l-.286,.035)
        for z in ([-.55,.488] if j in (0,3) else [-.68,.28,1.08]):
            box(D,x+side*.113,.844,z,.009,.594,.012)
            if z>0:box(S,x+side*.128,1.068,z-.125,.033,.036,.177,.009)
        decal(j,(x+side*.14,.841,-.078),(0,0,-side*.49),.47)
        if jeep:
            for c,b,radius in [(S,.025,.148),(L,.012,.116)]:
                tube(c,(side*.578,.954,-l+.1),(side*.578,.954,-l+b),radius,20)
            tube(K,(x,1.18,.62),(x,height,.62),.042)
            tube(K,(x,height,.62),(x,1.182,end),.04)
            tube(K,(x,height,.62),(x,height,top),.04)
            for c,z,radius in [(D,-l-.026,.113),(L,-l-.037,.093)]:
                tube(c,(side*.29,.727,-l+.09),(side*.29,.727,z),radius,16)
            tube("983b23",(side*.49,.52,-l),(side*.49,.43,-l-.1),.038)
        else:
            box(L,side*.63,.967,-l+.041,.338,.17,.09,.03)
            box(O,side*.756,.835,-l+.04,.106,.06,.07)
            box(G,x,1.49,(top+end)/2,.008,height-1.19,end-top)
            for z in [.32,end]+([1.11] if j==1 else []):
                box(P,x,1.51,z,.079,height-1.139,.089,.019)
            if pick:
                tube(S,(x,1.19,1.22),(x,1.816,1.22),.044)
                tube(S,(x,1.778,1.22),(x,1.19,1.89),.044)
        tube(P,(x,1.16,front),(x,height,top),.047)
        tube(K,(x,1.212,front+.13),(x*1.27,1.381,front+.132),.019)
        box(D,x*1.27,1.411,front+.132,.19,.172,.076,.028)
        box(G,x*1.27,1.411,front+.174,.167,.141,.01)
        box(D,side*.396,1.264,.536,.493,.558,.178,.066,.14)
        box(K,side*.396,1.586,.604,.28,.211,.149,.055)
        box(D,x*.933,.918,l-.117,.237,.382,.075,.023)
        for y,c in [(.815,L),(.932,"fa0907"),(1.049,O)]:
            box(c,x*.933,y,l-.075,.214,.103,.056,.012)
    box(K,0,1.166,front+.106,2*w-.03,.233,.36,.043)
    part(G,[(-w,1.19,front),(w,1.19,front),(w,height,top),(-w,height,top)],[(0,1,2,3)])
    box(P,0,height,top,w*2+.08,.072,.094,.017)
    if jeep:
        tube(K,(-w,height,.62),(w,height,.62),.045)
        tube(K,(-w,1.195,.62),(w,height,.62),.032)
        tube(D,(-.823,1.02,-.811),(-.823,1.937,-.704),.059)
        box(D,-.823,1.927,-.738,.143,.116,.197,.032)
        box("626646",-.508,1.22,l+.02,.311,.536,.163,.042)
        for d in [-1,1]:tube(K,(-.508+d*.11,1.41,l+.11),(-.508-d*.11,1.042,l+.11),.017)
        start=len(verts)
        wheel(0,0,0)
        for i in range(start,len(verts)):
            x,z,y=verts[i]
            verts[i]=(-z+.129,-l+x,y+1.138)
    else:
        box(P,0,height,(top+end)/2,w*2+.115,.111,end-top+.144,.048)
        box(G,0,1.495,end,w*2,.573,.034)
        if pick:
            tube(S,(-w,1.816,1.22),(w,1.816,1.22),.044)
            box(K,0,1.177,1.784,1.42,.01,1.288)
        if j==1:
            for x in [-.66,.66]:tube(D,(x,height+.096,-.12),(x,height+.096,2.),.036)
    box(P,0,.929,l-.152,2*w-.224,.449,.105,.027)
    box(K,0,1.043,l-.086,.251,.062,.052,.01)
    save(name)
exec(Path("tools/cars/cabin.py").read_text(encoding="utf-8-sig"))

