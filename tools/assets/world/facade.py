"""16 facade cells (4x4, 512 px each) rendered from modelled windows, doors and shop fronts. Alpha = 0 where the building's own wall shows."""
import bpy,random,math,numpy as np
random.seed(11); S=512; sc=bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
scan=bpy.data.images.load("/content/job/scans/scan_color.png"); 
def mat(name,col=None,layer=None,rough=.7,scale=1.,mul=(1,1,1),emit=0,metal=0,noise=.0,rot=0):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; b=n["Principled BSDF"]; b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    if layer is not None:
        t=n.new("ShaderNodeTexImage"); t.image=scan; g=n.new("ShaderNodeNewGeometry"); sp=n.new("ShaderNodeSeparateXYZ"); l.new(g.outputs["Position"],sp.inputs[0]); fr=[]
        for ax in (("X","Z") if not rot else ("Z","X")):
            mm=n.new("ShaderNodeMath"); mm.operation="MULTIPLY"; mm.inputs[1].default_value=scale; l.new(sp.outputs[ax],mm.inputs[0]); f=n.new("ShaderNodeMath"); f.operation="FRACT"; l.new(mm.outputs[0],f.inputs[0]); fr.append(f)
        d=n.new("ShaderNodeMath"); d.operation="MULTIPLY_ADD"; d.inputs[1].default_value=1/16; d.inputs[2].default_value=(15-layer)/16; l.new(fr[1].outputs[0],d.inputs[0]); c=n.new("ShaderNodeCombineXYZ"); l.new(fr[0].outputs[0],c.inputs[0]); l.new(d.outputs[0],c.inputs[1]); l.new(c.outputs[0],t.inputs[0])
        x=n.new("ShaderNodeMix"); x.data_type="RGBA"; x.blend_type="MULTIPLY"; x.inputs[0].default_value=1; l.new(t.outputs[0],x.inputs[6]); x.inputs[7].default_value=(*mul,1); l.new(x.outputs[2],b.inputs["Base Color"])
    else:
        nz=n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value=6; nz.inputs["Detail"].default_value=8; r=n.new("ShaderNodeMix"); r.data_type="RGBA"; g=n.new("ShaderNodeNewGeometry"); l.new(g.outputs["Position"],nz.inputs["Vector"]); r.inputs[6].default_value=(*[c*.55 for c in col],1); r.inputs[7].default_value=(*[min(1,c*1.35) for c in col],1); l.new(nz.outputs[0],r.inputs[0]); l.new(r.outputs[2],b.inputs["Base Color"])
    if emit: b.inputs["Emission Color"].default_value=(*col,1); b.inputs["Emission Strength"].default_value=emit
    return m
wood=mat("wood",layer=14,scale=.5,mul=(2.2,2.0,1.8),rot=1); wdk=mat("wdk",layer=14,scale=.6,mul=(1.2,1.1,1.0)); teal=mat("teal",layer=14,scale=.5,mul=(1.3,4.2,5.0),rot=1); grey=mat("greywood",layer=14,scale=.5,mul=(2.6,3.4,4.6),rot=1); white=mat("whitep",(.62,.60,.55)); red=mat("redp",(.36,.08,.05)); green=mat("greenp",(.07,.19,.13)); steel=mat("steel",(.23,.25,.26),rough=.45,metal=.3); iron=mat("iron",(.06,.06,.06),rough=.5); conc=mat("conc",layer=7,scale=.4,mul=(1.1,1.15,1.3)); dark=mat("dark",(.018,.016,.014)); room=mat("room",(.10,.08,.06)); cur=mat("cur",(.38,.25,.16)); cur2=mat("cur2",(.22,.27,.30)); blue=mat("blueshut",(.13,.22,.30),rough=.5,metal=.2); zinc=mat("zinc",(.30,.31,.31),rough=.5,metal=.3)
glass=mat("glass",(.035,.05,.06),rough=.08); goods=[mat(f"g{i}",c) for i,c in enumerate([(.55,.12,.07),(.62,.42,.08),(.12,.30,.13),(.10,.18,.42),(.60,.55,.45),(.45,.20,.08),(.30,.08,.18),(.70,.60,.15)])]
C=[0,0]; R=None
def box(x,z,w,h,y,d,m,b=.008):
    """centre x, bottom z, width, height; y = front plane (negative = toward viewer), d = depth"""
    bpy.ops.mesh.primitive_cube_add(size=1,location=(C[0]+x,y+d/2,C[1]+z+h/2)); o=bpy.context.object; o.scale=(w,d,h); bpy.ops.object.transform_apply(location=False,scale=True)
    if b: md=o.modifiers.new("b","BEVEL"); md.width=min(b,w*.2,h*.2,d*.3); md.segments=2
    o.data.materials.append(m); return o
def frame(x,z,w,h,t,y,d,m): box(x-w/2+t/2,z,t,h,y,d,m); box(x+w/2-t/2,z,t,h,y,d,m); box(x,z,w,t,y,d,m); box(x,z+h-t,w,t,y,d,m)
def window(x,z,w,h,m,panes=2,rows=2,curtain=None,sill=conc,lintel=conc):
    box(x,z-.02,w+.02,h+.04,.17,.02,room,0); frame(x,z,w,h,.075,-.01,.16,m); box(x,z,w,h,.10,.01,glass,0)
    if curtain: box(x-w*.27,z,w*.40,h,.085,.01,curtain,0)
    for k in range(1,panes): box(x-w/2+w*k/panes,z,.055,h,.03,.07,m)
    for k in range(1,rows): box(x,z+h*(.68 if rows==2 else k/rows),w,.045,.04,.06,m)
    if sill: box(x,z-.09,w+.22,.09,-.09,.2,sill,.015)
    if lintel: box(x,z+h,w+.34,.17,-.015,.05,lintel,.01)
def planks(x,z,w,h,y,m,n):
    for k in range(n): box(x-w/2+w*(k+.5)/n,z,w/n-.006,h,y+random.uniform(0,.008),.03,m,.004)
def shutter(x,z,w,h,m,y=.05):
    n=int(h/.085)
    for k in range(n): box(x,z+k*.085,w,.078,y+(k%2)*.006,.03,m,.012)
    box(x,z,w,.07,y-.02,.05,m); 
    for s in(-1,1): box(x+s*(w/2+.03),z,.07,h+.03,y-.05,.10,iron)
def shop(open_=True,kind=0,back=room):
    W,H=2.8,2.35; 
    for s in(-1,1): box(s*(W/2+.12),0,.22,H+.12,-.02,.3,conc)
    box(0,H,W+.45,.14,-.05,.3,conc)
    if not open_: return W,H
    box(0,0,W,H,1.25,.02,back,0); box(0,H-.02,W,.02,0,1.25,back,0); box(0,0,W,.02,0,1.25,conc,0)
    for s in(-1,1): box(s*W/2,0,.02,H,0,1.25,back,0)
    return W,H
def cell(i):
    global C; C=[(i%4)*4.,-(i//4)*4.]
    if i==0: window(0,.95,1.15,1.3,wood,2,2,cur)
    if i==1:
        window(0,.95,1.25,1.3,white,2,1,None)
        for k in range(9): box(-.56+k*.14,.97,.014,1.26,-.035,.014,iron,0)
        for z in(1.3,1.9): box(0,z,1.22,.02,-.04,.02,iron,0)
    if i==2:
        window(0,.9,1.0,1.35,teal,2,2,cur2)
        for s in(-1,1): planks(s*.78,.9,.5,1.35,-.045,teal,4); box(s*.78,1.1,.48,.07,-.07,.03,teal); box(s*.78,1.95,.48,.07,-.07,.03,teal)
    if i==3: window(.1,1.15,.72,.9,grey,1,2,cur,None,wdk)
    if i==4:
        box(0,0,1.0,2.1,.16,.02,dark,0); frame(0,0,1.08,2.14,.09,-.02,.2,wood); planks(0,.05,.9,2.0,.06,wdk,5)
        for z in(.35,1.05,1.75): box(0,z,.86,.10,.035,.03,wdk)
        box(0,2.14,1.5,.15,-.02,.06,wdk); box(.32,1.0,.04,.12,.0,.04,iron)
    if i==5:
        frame(0,0,1.7,2.2,.06,-.01,.12,iron)
        for s in(-1,1):
            box(s*.42,.04,.78,2.1,.05,.03,green)
            for a,b in((.2,.55),(.95,.45),(1.55,.4)): frame(s*.42,a,.62,b,.035,.02,.04,green)
        box(0,2.2,2.0,.16,-.02,.06,conc)
    if i==6:                                   # carved Balti lattice window
        window(0,.75,1.9,1.55,wood,3,1,None,wdk,wdk)
        for k in range(3):
            cx=-.61+k*.61
            for a in range(-3,4):
                for s in(-1,1): o=box(cx,.80,.018,.62,.0,.02,wood,0); o.rotation_euler[1]=s*math.radians(45); o.location.x+=a*.14; o.location.z+=.0
            frame(cx,.80,.56,.68,.05,-.02,.05,wood)
    if i==7:
        box(-.5,2.2,.35,.28,.05,.02,dark,0); frame(-.5,2.2,.4,.32,.04,-.01,.08,conc); box(.75,0,.09,3.1,-.07,.09,zinc,.03)
        for z in(.5,1.6,2.7): box(.75,z,.15,.04,-.075,.09,iron)
    if i==8: W,H=shop(False); shutter(0,.02,W,H,zinc)
    if i==9:
        W,H=shop(False)
        for k in range(4): planks(-W/2+W*(k+.5)/4,.05,W/4-.02,H-.1,.04,[grey,teal][k//2],4); [box(-W/2+W*(k+.5)/4,z,W/4-.06,.10,.01,.035,[grey,teal][k//2]) for z in(.4,1.2,1.95)]
        box(0,1.1,.5,.035,-.02,.03,iron); box(0,1.0,.09,.12,-.03,.04,iron)
    if i in(10,11,12,14):
        W,H=shop(True)
    if i==10:
        for r in range(5):
            box(0,.35+r*.40,W-.1,.03,.85,.38,wdk); x=-W/2+.12
            while x<W/2-.15: w=random.uniform(.09,.2); h=random.uniform(.14,.32); box(x+w/2,.38+r*.40,w,h,.9+random.uniform(0,.05),.2,random.choice(goods),.01); x+=w+.012
        for k in range(7): bx=-W/2+.25+k*.39; box(bx,.02,.34,.42,.08,.4,wdk); [ (bpy.ops.mesh.primitive_uv_sphere_add(segments=8,ring_count=6,radius=.055,location=(C[0]+bx+random.uniform(-.13,.13),.1+random.uniform(0,.3),C[1]+.47+random.uniform(0,.05))),bpy.context.object.data.materials.append(goods[[0,1,2,7,5,1,0][k]])) for _ in range(26)]
    if i==11:
        for k in range(13): x=-W/2+.13+k*.21; h=random.uniform(1.1,1.9); m=random.choice(goods); box(x,H-.1-h,.19,h,.25+random.uniform(0,.12),.03,m,.01); [box(x,H-.1-h*q,.19,.03,.235,.02,random.choice(goods),0) for q in(.25,.5,.75,.93)]
        for k in range(5): box(-1.1+k*.55,.02,.48,random.uniform(.3,.6),.1,.4,random.choice(goods),.03)
        box(0,H-.12,W,.03,.2,.03,iron)
    if i==12:
        frame(0,0,W,H,.07,.02,.1,white); box(0,0,W,H,.08,.01,glass,0)
        for x in(-.47,.47): box(x,0,.06,H,.02,.09,white)
        box(-.95,.5,.7,.9,.07,.005,goods[4],0); box(.95,.7,.6,.5,.07,.005,goods[1],0)
    if i==13: W,H=shop(True,back=dark); shutter(0,1.25,W,H-1.25,blue); box(-.7,.02,.8,.75,.3,.5,wdk); box(.7,.02,.6,.5,.2,.4,goods[5],.02)
    if i==14:
        box(-.6,.02,1.5,.95,.12,.5,red); box(-.6,.95,1.55,.05,.08,.6,wdk); box(-.9,1.0,.3,.33,.3,.3,zinc,.05); box(-.35,1.0,.22,.2,.3,.2,zinc,.05); [box(.05+k*.09,1.0,.05,.09,.2,.05,glass) for k in range(5)]; box(.95,.02,.5,.45,.4,.4,wdk); box(0,1.3,W-.3,.8,1.2,.02,goods[1],0)
    if i==15: W,H=shop(False); planks(0,.03,W,H-.05,.05,grey,14); [box(0,z,W,.09,.02,.04,grey) for z in(.4,1.15,1.95)]
for i in range(16): cell(i)
ext={}
cam=bpy.data.cameras.new("c"); cam.type="ORTHO"; co=bpy.data.objects.new("c",cam); bpy.context.collection.objects.link(co); sc.camera=co; co.rotation_euler=(math.pi/2,0,0)
sc.render.engine="CYCLES"; sc.cycles.samples=48; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform="Standard"; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(1,1,1,1); w.node_tree.nodes["Background"].inputs[1].default_value=1.15
sl=bpy.data.lights.new("s","SUN"); sl.energy=.9; sl.angle=1.2; so=bpy.data.objects.new("s",sl); so.rotation_euler=(math.radians(50),0,math.radians(12)); bpy.context.collection.objects.link(so)
nm=bpy.data.materials.new("nm"); nm.use_nodes=True; n=nm.node_tree.nodes; l=nm.node_tree.links; g=n.new("ShaderNodeNewGeometry"); mm=n.new("ShaderNodeVectorMath"); mm.operation="MULTIPLY_ADD"; mm.inputs[1].default_value=(.5,-.5,.5); mm.inputs[2].default_value=(.5,.5,.5); e=n.new("ShaderNodeEmission"); l.new(g.outputs["Normal"],mm.inputs[0]); l.new(mm.outputs[0],e.inputs[0]); l.new(e.outputs[0],n["Material Output"].inputs[0])
W_=3.4; H_=3.15; sc.render.resolution_x=S; sc.render.resolution_y=S; sc.render.pixel_aspect_x=1; 
def shot(i,p):
    # anisotropic cell: render square covering 3.4 m, crop to 3.15 m tall and stretch
    co.location=((i%4)*4.,-6,-(i//4)*4.+W_/2); cam.ortho_scale=W_; sc.render.filepath=p; sc.render.image_settings.color_mode="RGBA"; sc.render.image_settings.color_depth="8"; bpy.ops.render.render(write_still=True)
for i in range(16): shot(i,f"/content/job/c{i}.png")
sc.view_settings.view_transform="Raw"; sc.cycles.samples=16; sc.view_layers[0].material_override=nm; sc.cycles.use_denoising=False
for i in range(16): shot(i,f"/content/job/n{i}.png")
import subprocess
subprocess.run(["python3","-m","pip","install","-q","pillow"],env={"PATH":"/usr/local/bin:/usr/bin:/bin"})
open("/content/job/pack.py","w").write('''
from PIL import Image,ImageDraw,ImageFont,ImageFilter,features
import numpy as np,urllib.request
S=512; A=Image.new("RGBA",(2048,2048)); N=Image.new("RGB",(2048,2048),(128,128,255))
for i in range(16):
    c=Image.open(f"c{i}.png").crop((0,int(512*(1-3.15/3.4)),512,512)).resize((S,S),Image.LANCZOS); n=Image.open(f"n{i}.png").crop((0,int(512*(1-3.15/3.4)),512,512)).resize((S,S),Image.LANCZOS)
    a=np.asarray(c).astype(float); al=a[:,:,3:]; # bleed colour under transparent pixels
    f=c.copy()
    for r in(4,16,60):
        b=np.asarray(Image.merge("RGBA",[Image.fromarray(np.uint8(np.clip(a[:,:,k]*al[:,:,0]/255,0,255))) for k in range(3)]+[c.getchannel("A")]).filter(ImageFilter.GaussianBlur(r))).astype(float); col=b[:,:,:3]*255/np.maximum(b[:,:,3:],1); a[:,:,:3]=np.where((al<8)&(b[:,:,3:]>2)&(a[:,:,:3].sum(-1,keepdims=True)<3),col,a[:,:,:3])
    A.paste(Image.fromarray(np.uint8(np.clip(a,0,255)),"RGBA"),((i%4)*S,(i//4)*S)); N.paste(Image.composite(n.convert("RGB"),Image.new("RGB",(S,S),(128,128,255)),n.getchannel("A")),((i%4)*S,(i//4)*S))
A.save("out/facade_color.png"); N.save("out/facade_normal.png"); print("raqm",features.check("raqm"))
g=lambda u,p: open(p,"wb").write(urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"asset-fetch/1.0"})).read())
g("https://github.com/google/fonts/raw/main/ofl/notonastaliqurdu/NotoNastaliqUrdu%5Bwght%5D.ttf","u.ttf"); g("https://github.com/google/fonts/raw/main/ofl/anton/Anton-Regular.ttf","e.ttf"); g("https://github.com/google/fonts/raw/main/ofl/oswald/Oswald%5Bwght%5D.ttf","o.ttf")
T=[("KARAKORAM GENERAL STORE","قراقرم جنرل اسٹور"),("INDUS CLOTH HOUSE","انڈس کلاتھ ہاؤس"),("KHUBANI DRY FRUIT","خوبانی ڈرائی فروٹ"),("SINDHU TEA HOUSE","سندھو چائے خانہ"),("DEOSAI TRAVELS","دیوسائی ٹریولز"),("BALTI KITCHEN","بلتی کچن"),("NEW VALLEY MEDICAL STORE","نیو ویلی میڈیکل اسٹور"),("SHIGAR HARDWARE","شگر ہارڈویئر"),("SATPARA BAKERS","سدپارہ بیکرز"),("GILGIT AUTO WORKS","گلگت آٹو ورکس"),("POPLAR BOOK DEPOT","پاپلر بک ڈپو"),("SNOW LEOPARD CRAFTS","سنو لیپرڈ کرافٹس"),("KHAPLU SHAWLS","خپلو شال ہاؤس"),("APRICOT GUEST HOUSE","ایپریکاٹ گیسٹ ہاؤس"),("K2 MOBILE CENTRE","کے ٹو موبائل سینٹر"),("BALTISTAN TAILORS","بلتستان ٹیلرز")]
P=[((20,62,92),(240,235,215)),((150,34,26),(248,232,200)),((232,196,70),(110,24,18)),((26,84,58),(240,232,200)),((236,232,222),(24,58,110)),((90,30,40),(238,210,120)),((238,238,232),(30,110,70)),((34,36,40),(236,196,80))]
rng=np.random.default_rng(5); o=Image.new("RGB",(1024,1024))
for i,(e,u) in enumerate(T):
    bg,fg=P[i%8]; m=Image.new("RGB",(1024,256),bg); d=ImageDraw.Draw(m); d.rectangle((8,8,1015,247),outline=fg,width=5)
    fu=ImageFont.truetype("u.ttf",84); w=d.textlength(u,font=fu,direction="rtl",language="ur"); d.text((512-min(w,940)/2,-12),u,font=fu,fill=fg,direction="rtl",language="ur")
    fe=ImageFont.truetype("e.ttf",54); w=d.textlength(e,font=fe); d.text((512-w/2,166),e,font=fe,fill=fg)
    a=np.asarray(m.resize((512,128),Image.LANCZOS)).astype(float); n=np.asarray(Image.fromarray(np.uint8(rng.random((16,64))*255)).resize((512,128),Image.BICUBIC))/255.; sp=np.asarray(Image.fromarray(np.uint8(rng.random((128,512))*255)).filter(ImageFilter.GaussianBlur(1)))/255.
    dust=np.array([150,135,112.]); k=np.clip(.12+n*.38+(np.linspace(0,1,128)[:,None]**3)*.25,0,.7)[...,None]; a=a*(1-k)+dust*k; a=np.where((sp>.72)[...,None]&(n>.55)[...,None],a*.6+40,a); o.paste(Image.fromarray(np.uint8(np.clip(a,0,255))),((i%2)*512,(i//2)*128))
o.save("out/signs.png")
''')
r=subprocess.run(["python3","pack.py"],cwd="/content/job",env={"PATH":"/usr/local/bin:/usr/bin:/bin","HOME":"/root"},capture_output=True,text=True); print(r.stdout,r.stderr[-1500:]); assert r.returncode==0
