"""16 shop interiors, one for each sign in signs.png, seen square-on. 4x4 cells of 512 px, each 2.7 x 2.2 m of back wall.
blender -b --python tools/assets/world/interiors.py -- OUTDIR     city_trim.gdshader adds side walls, floor, ceiling and parallax."""
import bpy,random,math,sys
from mathutils import Matrix,Vector
out=sys.argv[sys.argv.index("--")+1]; sc=bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
W,H=2.7,2.2; M={}; C=Vector((0,0,0)); R=random.Random(4)
def mat(c,rough=.6,metal=0.,emit=0.):
    k=(c,rough,metal,emit)
    if k not in M:
        m=bpy.data.materials.new("m"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; rgb=[(int(c[i:i+2],16)/255)**2.2 for i in(0,2,4)]
        b.inputs["Base Color"].default_value=(*rgb,1); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
        if emit: b.inputs["Emission Color"].default_value=(*rgb,1); b.inputs["Emission Strength"].default_value=emit
        M[k]=m
    return M[k]
bpy.ops.mesh.primitive_cube_add(size=1); CUBE=bpy.context.object.data; bpy.ops.mesh.primitive_cylinder_add(vertices=20,radius=.5,depth=1); CYL=bpy.context.object.data
bpy.ops.mesh.primitive_uv_sphere_add(segments=14,ring_count=9,radius=.5); BALL=bpy.context.object.data; bpy.ops.mesh.primitive_torus_add(major_radius=.4,minor_radius=.1,major_segments=28,minor_segments=10); TOR=bpy.context.object.data
for d in(CYL,BALL,TOR):
    for p in d.polygons: p.use_smooth=True
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def put(mesh,x,y,z,sx,sy,sz,c,rot=(0,0,0),**k):
    o=bpy.data.objects.new("o",mesh.copy()); o.data.materials.clear(); o.data.materials.append(mat(c,**k)); o.location=C+Vector((x,y,z)); o.scale=(sx,sy,sz); o.rotation_euler=rot; bpy.context.collection.objects.link(o); return o
# x centre, z bottom, y distance from the back wall towards the viewer (negative y in the scene)
def box(x,z,y,w,h,d,c,r=0.,**k):
    o=put(CUBE,x,-y,z+h/2,w,d,h,c,(0,r,0),**k)
    if min(w,h,d)>.03: b=o.modifiers.new("b","BEVEL"); b.width=.006/max(w,h,d); b.segments=2
    return o
def cyl(x,z,y,r,h,c,**k): return put(CYL,x,-y,z+h/2,2*r,2*r,h,c,**k)
def disc(x,z,y,r,h,c,**k): return put(CYL,x,-y,z,2*r,2*r,h,c,(math.pi/2,0,0),**k)
def ball(x,z,y,r,c,s=1.,**k): return put(BALL,x,-y,z,2*r,2*r,2*r*s,c,**k)
def ring(x,z,y,r,c,flat=False,th=1.,**k): return put(TOR,x,-y,z,2*r,2*r,2*r*th,c,(0,0,0) if flat else (math.pi/2,0,0),**k)
def pick(s): return R.choice(s.split())
BRIGHT="a8432f c08a35 3f7049 2f5e86 c9bfa5 7f2f45 b9652f 477f86 d3b24c 5b4a7a"; WOOL="8f3a2c 2b5f66 a8672f 6f2f48 35587a 8c7a4c c7b896 4c3a33 657a55 a04f5a"; FRUIT="d18a34 a2482f 9c6f3c c7a262 7a4528 b8a05a"; WOOD="6e4a31"; DK="3b2a20"; STEEL="8b8f90"
def wall(c): box(0,0,-.02,W+.1,H+.1,.04,c,rough=.9)
def shelves(zs,c=WOOD,d=.32,ups=4,x0=-W/2,x1=W/2):
    for z in zs: box((x0+x1)/2,z-.03,d/2,x1-x0,.03,d,c)
    for i in range(ups): box(x0+(x1-x0)*i/(ups-1),0,d/2,.035,H,d,c)
def packs(z,h,pal=BRIGHT,x0=-W/2+.05,x1=W/2-.05,d=.3,wmin=.07,wmax=.17,gap=.03):
    x=x0
    while x<x1-wmin:
        w=R.uniform(wmin,wmax); q=R.uniform(.55,.95)*h; c=pick(pal); n=R.randint(1,4)
        for _ in range(n):
            if x+w>x1: break
            hh=q*R.uniform(.97,1.); y=d-.08+R.uniform(-.02,.01); box(x+w/2,z,y,w*.94,hh,.14,c,R.uniform(-.012,.012)); box(x+w/2,z+hh*.55,y+.071,w*.8,hh*.24,.004,pick("d8d0bb c9b06a e0dccf")); x+=w
        if R.random()<.3: x+=gap*R.random()*3
def jars(z,x0,x1,pal=FRUIT,r=.062,h=.2,d=.24):
    x=x0+r
    while x<x1-r+.01: cyl(x,z,d,r,h*.8,pick(pal),rough=.25); cyl(x,z+h*.8,d,r*.86,h*.17,pick("9b3a2c c2a24b 4b6a7a"),rough=.4); x+=2*r+.014
def rolls(z,rows,x0,x1,pal=WOOL,r=.055,d=.3):
    for j in range(rows):
        x=x0+r+(j%2)*r
        while x<x1-r: c=pick(pal); disc(x,z+r+j*r*1.76,d*.5,r,d,c,rough=.9); disc(x,z+r+j*r*1.76,d*.5+.004,r*.3,d,"b9a88a"); x+=2*r+.004
def folded(z,x0,x1,n,pal=WOOL,w=.26,d=.3):
    x=x0+w/2
    while x<x1-w/2+.02:
        q=z
        for _ in range(n+R.randint(-1,0)): t=R.uniform(.035,.052); box(x+R.uniform(-.008,.008),q,d/2,w*.93,t,d,pick(pal),R.uniform(-.015,.015),rough=.95); q+=t+.002
        x+=w+.012
def hang(x,z,w,h,c,y=.1,trim=None):
    for i in range(7): t=(i-3)/7; box(x+t*w,z-h+.012*math.sin(i*2),y+.018*math.sin(i*2.1),w/7+.006,h,.012,c,rough=.95)
    if trim:
        for q in(.05,.12,.8,.93): box(x,z-h+h*q,y+.032,w*.99,.022,.004,trim,rough=.95)
def sack(x,y,c,top,r=.17,h=.4):
    cyl(x,0,y,r,h*.9,c,rough=.95); ring(x,h*.9,y,r*1.08,c,True,.9,rough=.95); ball(x,h*.88,y,r*.92,top,.55,rough=.8)
    for _ in range(26): a=R.uniform(0,6.28); q=R.uniform(0,.8)*r; ball(x+q*math.cos(a),h*.88+r*.5*math.sqrt(max(0,1-(q/r)**2)),y+q*math.sin(a),.02,top,.8)
def tube(z,w=1.2,x=0): box(x,z,.1,w,.035,.05,"f2ead6",emit=1.6)
def table(x,y,w,h,d,c): box(x,h-.04,y,w,.04,d,c); [box(x+s*(w/2-.04),0,y+t*(d/2-.04),.05,h-.04,.05,c) for s in(-1,1) for t in(-1,1)]
def kettle(x,z,y,r,c=STEEL): ball(x,z+r*.8,y,r,c,.85,rough=.25,metal=.7); cyl(x,z+r*1.5,y,r*.4,r*.25,c,rough=.25,metal=.7); ring(x,z+r*1.75,y,r*.55,"2c2a28",th=.7); box(x+r*1.1,z+r*.7,y,r*.8,r*.18,r*.18,c,-.6,metal=.7,rough=.25)
def poster(x,z,w,h,sky="7fa3b8"):
    box(x,z,.01,w+.05,h+.05,.02,"d8d2c2"); box(x,z+.025,.022,w,h,.01,sky)
    for i,(dx,s,c) in enumerate([(-.25,.62,"6d7780"),(.22,.74,"8c949a"),(0,.45,"57604f")]):
        v=[(x+dx*w-s*w*.42,z+.025),(x+dx*w+s*w*.42,z+.025),(x+dx*w,z+.025+s*h)]; v=[(min(max(a,x-w/2),x+w/2),b) for a,b in v]
        for vs,cc in((v,c),([(v[2][0]+(v[0][0]-v[2][0])*.3,v[2][1]-s*h*.3),(v[2][0]+(v[1][0]-v[2][0])*.3,v[2][1]-s*h*.3),v[2]],"dfe3e4")):
            if cc=="dfe3e4" and i==2: continue
            m=bpy.data.meshes.new("t"); m.from_pydata([(a,0,b) for a,b in vs],[],[(0,1,2)]); put(m,0,-(.03+i*.002+(cc=="dfe3e4")*.001),0,1,1,1,cc)
def shop(i):
    if i==0:
        wall("8a7a5e"); shelves([.55,.93,1.31,1.69,2.06]); [packs(z,.32) for z in(.55,.93,1.31,1.69)]; [sack(-1.1+k*.44,.32,pick("b9a583 a8946c c4b28f"),pick("d8cfb4 b98a4a 8d5a35 c9b06a")) for k in range(6)]
    elif i==1:
        wall("9a927f"); shelves([.5,1.0,1.5,2.0],ups=3); [rolls(z,3,-W/2+.05,W/2-.05,r=.066) for z in(.5,1.0,1.5)]
        for k in range(9): box(-1.17+k*.29,0,.36,.17,R.uniform(.75,1.15),.1,pick(WOOL),R.uniform(-.05,.05),rough=.95)
    elif i==2:
        wall("7d6a49"); shelves([.72,1.08,1.44,1.80],ups=5); [jars(z,-W/2+.05,W/2-.05) for z in(.72,1.08,1.44,1.80)]
        [sack(-1.15+k*.33,.36,"b7a27c",["d18a34","a86a3a","e0cfa8","7a4528","c98b2e","5a3524","cdb27c","b55a2a"][k],.15,.52) for k in range(8)]
        for k in range(6): hang(-1.1+k*.44,H-.02,.05,.3+.06*(k%3),"c77a2c",.36)
    elif i==3:
        wall("3f7672"); box(0,0,.01,W,.8,.02,"2f5552"); poster(-.75,1.2,.75,.5); box(.65,1.62,.12,1.1,.035,.24,WOOD); [cyl(.2+k*.1,1.655,.14,.034,.08,pick("e6e0d0 c9a24b 9cc0c4"),rough=.3) for k in range(10)]
        table(.62,.32,1.15,.78,.5,DK); kettle(.3,.78,.32,.13); kettle(.66,.78,.36,.1,"4e5254"); cyl(1.0,.78,.32,.12,.42,"b08d4a",metal=.8,rough=.3); ball(1.0,1.22,.32,.09,"b08d4a",metal=.8,rough=.3)
        box(-.72,.40,.32,1.1,.05,.32,WOOD); [box(-.72+s*.45,0,.32,.06,.4,.28,WOOD) for s in(-1,1)]; box(-.72,.45,.32,1.05,.03,.3,"8f3a2c",rough=.95); tube(2.05)
    elif i==4:
        wall("cbc5b4"); poster(-.82,1.12,.8,.62); poster(.05,1.12,.66,.62,"95aebb"); poster(.83,1.12,.62,.62,"8a9fb4"); table(.1,.42,1.5,.76,.5,"5d4130"); box(.1,.1,.66,1.4,.6,.02,"6e4e39"); box(.45,.78,.4,.42,.3,.03,"23272a"); box(-.35,.76,.42,.3,.05,.22,"d8d2c2"); box(-1.1,.42,.35,.42,.06,.4,"2f5e86"); box(-1.1,.48,.18,.42,.45,.05,"2f5e86"); [box(-1.1+s*.17,0,.35,.03,.42,.35,"33383b") for s in(-1,1)]; tube(2.05); box(1.15,0,.25,.35,.95,.3,"767d80")
    elif i==5:
        wall("a58d6a"); box(0,0,.01,W,1.0,.02,"c9c3b0"); box(-.35,0,.35,1.7,.72,.5,"8a8273"); [ (cyl(-.95+k*.56,.72,.36,.21-.02*k,.2+.04*k,["2c2a28",STEEL,"5a4536"][k],metal=.5,rough=.4),ring(-.95+k*.56,.93+.04*k,.36,.215-.02*k,STEEL,True,.4,metal=.6)) for k in range(3)]
        shelves([1.45],WOOD,.3,2); [cyl(-1.15+k*.23,1.45,.17,.085,R.uniform(.1,.24),pick("8b8f90 a8a49a b08d4a"),metal=.7,rough=.3) for k in range(11)]; [disc(-1.0+k*.3,1.28,.05,.1,.02,pick("8b8f90 3a3836"),metal=.6,rough=.35) for k in range(7)]; [cyl(.85,k*.18,.36,.2,.17,"c9a97a") for k in range(1)]; [cyl(.92,.02+k*.05,.35,.19,.04,"d3b688",rough=.9) for k in range(9)]; tube(2.08)
    elif i==6:
        wall("d0d0c6"); shelves([.35,.65,.95,1.25,1.55,1.85],"c4c8c4",.24,6); [packs(z,.24,"dcdcd2 c9d4cf d8c9b8 4d8a78 3f6f9a b8574a e3dfd0",d=.24,wmin=.05,wmax=.1) for z in(.35,.65,.95,1.25,1.55,1.85)]; box(0,0,.18,W,.3,.3,"b7bcb8"); box(-.08,1.93,.27,.09,.24,.02,"3a8a56"); box(-.08,2.005,.272,.24,.09,.02,"3a8a56"); tube(2.12,1.0,.8)
    elif i==7:
        wall("6f675a"); shelves([.42,.74],WOOD,.34,4); [[cyl(-1.2+k*.2,z,.22,.085,.22,pick("c9bfa5 b5482f 2f5e86 d3b24c 4b7a5a"),rough=.35) for k in range(13)] for z in(.42,.74)]; box(0,1.12,.02,W,1.05,.03,"8a7150")
        for k in range(9): x=-1.2+k*.3; box(x,1.25,.06,.035,.36,.03,"8a5a34"); (box(x,1.58,.07,.17,.07,.05,"55595b",metal=.6) if k%3 else ring(x,1.64,.07,.09,"55595b",metal=.6))
        for k in range(7): ring(-1.1+k*.36,1.98,.09,.12,pick("2f5e86 c08a35 3a3a38 a8432f 3f7049"),th=1.3)
        for k in range(8): cyl(.75+k*.065,0,.42,.022,1.7+.05*(k%3),pick("9aa0a2 c5c8c6 7a7f80"),metal=.5)
        [cyl(-1.1+k*.31,0,.42,.13,.27,pick("a8432f 2f5e86 8b8f90 3f7049"),rough=.4) for k in range(5)]
    elif i==8:
        wall("b99c72"); shelves([.98,1.32,1.66],"8a6240",.34,3)
        for z in(.98,1.32,1.66):
            for k in range(13): c=pick("b87a3c c98f4c a8662f d5a765"); (ball(-1.2+k*.2,z+.06,.22,.09,c,.62) if (k//3)%2 else box(-1.2+k*.2,z,.22,.16,.12,.26,c))
        box(0,0,.36,W,.32,.5,"8f6a4a"); box(0,.32,.36,W,.03,.5,"d8d2c2"); box(0,.62,.36,W,.03,.5,"d8d2c2"); box(0,.35,.1,W,.27,.02,"e2d9c2",emit=.35); [ (cyl(-1.15+k*.33,.35,.4,.12,.11,pick("e3d6c0 7a4030 d99aa0 efe6d2"),rough=.5),ball(-1.15+k*.33,.48,.4,.03,"a8302a")) for k in range(8)]; tube(2.06)
    elif i==9:
        wall("5d5f5c"); box(0,0,.01,W,.9,.02,"3c4a55")
        for k in range(4): [ring(-1.05+k*.46,.29+j*.0,.16+j*.17,.29,"232323",th=1.1,rough=.85) for j in range(2)]
        for k in range(6): ring(-1.1+k*.44,1.75,.1,.25,"262626",th=.9,rough=.85)
        shelves([.75,1.1],"6a6e70",.3,3,-W/2,W/2); packs(1.1,.3,"b8432f d0a63a 30587c c9c4b4 2f2f30"); [cyl(-1.2+k*.16,.75,.2,.055,.23,pick("c99a2c a8302a 2f5e86 3f7049 2b2b2b"),rough=.3) for k in range(16)]; box(1.0,0,.35,.6,.72,.35,"a8362c",rough=.35); [box(1.0,.1+q*.15,.53,.5,.02,.01,STEEL,metal=.7) for q in range(4)]
    elif i==10:
        wall("7a6a55"); shelves([.4,.76,1.12,1.48,1.84],"5e3f2a",.27,5)
        for z in(.04,.4,.76,1.12,1.48,1.84): packs(z,.33,"7a2f2a 2f4a66 3f5e48 b39455 c9bfa5 4a3a55 8a5a34 26343c a8674a",d=.27,wmin=.022,wmax=.05)
        for k in range(6): box(-1.05+k*.42,0,.42,.3,.04*(3+k%4),.22,pick("c9bfa5 a8674a 2f4a66 b39455"))
    elif i==11:
        wall("93805f"); hang(-.88,2.12,.75,1.45,"8f3a2c",.06,"d3b277"); hang(.02,2.12,.8,1.2,"2b4f5f",.06,"c9a35c"); hang(.9,2.12,.68,1.5,"6f2f48",.06,"d8c49a")
        for x,z,c in((-.88,1.4,"d3b277"),(.02,1.52,"c98a3c"),(.9,1.37,"d8c49a")): [box(x,z-s/2+dz,.1+s*.0,s,s,.004,cc,math.pi/4) for s,cc,dz in((.34,c,0),(.22,"3a2a26",0),(.11,c,0))]
        table(0,.36,2.5,.55,.34,WOOD); [cyl(-1.1+k*.27,.55,.36,R.uniform(.06,.1),R.uniform(.12,.3),pick("8a5a34 b08d4a a8672f 5a3a28 9a9c98"),rough=.45) for k in range(9)]; [box(-1.0+k*.5,.0,.4,.34,.3,.3,pick("7a5236 5a3a28")) for k in range(5)]
    elif i==12:
        wall("a39a86"); shelves([.42,.82],WOOD,.32,4); [folded(z,-W/2+.05,W/2-.05,7) for z in(.04,.42,.82)]; box(0,2.08,.12,W,.03,.03,DK)
        for k in range(8): c=pick(WOOL); hang(-1.17+k*.335,2.08,.31,R.uniform(.72,.86),c,.12,pick("d8c49a c98a3c c7b896 3b2a26"))
    elif i==13:
        wall("b7a98a"); box(-.85,0,.03,.85,1.95,.04,"5a3a28"); [box(-.85,.12+q*.62,.06,.62,.5,.02,"6e4a31") for q in range(3)]; ball(-.52,.95,.1,.03,"b08d4a",metal=.8); box(.55,1.15,.03,.8,.55,.04,"5e3f2a"); [ (box(.25+(k%5)*.15,1.22+.17*(k//5),.07,.03,.1,.01,"c9a24b",metal=.7,rough=.3)) for k in range(15)]; box(.5,0,.45,1.5,.98,.35,"6e4a31"); box(.5,.98,.45,1.6,.05,.45,"3b2a20"); [box(-.05+k*.37,.12,.63,.3,.7,.02,"7d583c") for k in range(4)]; box(.3,1.03,.45,.34,.03,.24,"d8d2c2"); cyl(1.05,1.03,.42,.07,.13,"8f3a2c"); [ball(1.05+.07*math.cos(a),1.25+.05*math.sin(a*2),.42+.07*math.sin(a),.06,"4b6a3a") for a in range(6)]; poster(.0,1.55,.0001,.0001); disc(1.1,1.65,.03,.14,.03,"d8d2c2"); tube(2.08,.9,.4)
    elif i==14:
        wall("b9c4c8"); box(0,1.72,.05,W,.36,.05,"2f6f9a",emit=.5); [box(-1.1+k*.55,1.78,.08,.36,.22,.01,pick("d8e0e2 e2c35a 5ab0b8 d87a5a"),emit=.4) for k in range(5)]; shelves([.95,1.2,1.45],"d3d8d8",.14,2)
        for z in(.95,1.2,1.45):
            for k in range(19): c=pick("1f2326 2a4a66 7a2f3a c9ced0 3a5a4a"); box(-1.24+k*.137,z,.12,.075,.155,.012,"24282b"); box(-1.24+k*.137,z+.012,.127,.064,.13,.004,pick("5a9ab8 c97a5a 6ab08a d8c45a 8a7ab8 e0e4e4"),emit=.35)
        box(0,0,.38,W,.55,.4,"8f9698"); box(0,.55,.38,W,.28,.4,"cfd8da",emit=.12); [box(-1.2+k*.2,.64,.585,.09,.13,.004,pick("24282b 3a5a7a c9ced0")) for k in range(13)]; box(0,.83,.38,W,.03,.42,"d8dcdc"); tube(2.12)
    else:
        wall("a8987c"); box(0,1.98,.14,W,.03,.03,STEEL,metal=.7)
        for k in range(8):
            x=-1.17+k*.333; c=pick("c9c0a8 7a8a94 5a4a3a 8f9a80 b9a07a 3a4652 9a6a5a"); hang(x,1.95,.25,1.02,c,.14); [box(x+s*.15,1.35,.14,.07,.55,.03,c,s*-.12,rough=.95) for s in(-1,1)]; box(x,1.55,.2,.02,.36,.004,"e0dac8")
        table(.55,.42,1.1,.7,.42,WOOD); box(.5,.7,.42,.42,.04,.16,"1f1f20",rough=.3); box(.68,.74,.42,.07,.22,.1,"1f1f20",rough=.3); box(.5,.9,.42,.42,.07,.09,"1f1f20",rough=.3); disc(.74,.88,.44,.09,.03,"b8b8b4",metal=.6); folded(0,-1.3,-.1,9,"c9c0a8 7a8a94 5a4a3a 8f9a80 b9a07a 3a4652 9a6a5a",.29)
sc.render.engine="CYCLES"; pr=bpy.context.preferences.addons["cycles"].preferences
for t in("OPTIX","CUDA"):
    try:
        pr.compute_device_type=t; pr.get_devices(); [setattr(d,"use",True) for d in pr.devices]; sc.cycles.device="GPU"; break
    except Exception as e: print(t,e)
sc.cycles.samples=96; sc.cycles.use_denoising=True; sc.view_settings.view_transform="Standard"; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(.86,.92,1,1); w.node_tree.nodes["Background"].inputs[1].default_value=.75
def light(e,rot,size,c):
    l=bpy.data.lights.new("s","SUN"); l.energy=e; l.angle=size; l.color=c; o=bpy.data.objects.new("s",l); o.rotation_euler=rot; sc.collection.objects.link(o)
light(1.7,(math.radians(48),0,math.radians(14)),.7,(1,.95,.86)); cam=bpy.data.cameras.new("c"); cam.type="ORTHO"; cam.ortho_scale=W; co=bpy.data.objects.new("c",cam); co.rotation_euler=(math.pi/2,0,0); sc.collection.objects.link(co); sc.camera=co
sc.render.resolution_x=640; sc.render.resolution_y=int(round(640*H/W)); keep=set(bpy.data.objects); co.location=(0,-6,H/2); sc.render.image_settings.color_mode="RGB"
for i in range(16):
    shop(i); sc.render.filepath=f"{out}/r{i}.png"; bpy.ops.render.render(write_still=True)
    for o in [o for o in bpy.data.objects if o not in keep]: bpy.data.objects.remove(o)
