"""Executed by models.py. All designs drawn here, no source image or lettering."""
ruby, ochre, teal, navy, ivory, mint = "#993432","#d59a37","#227878","#263853","#e5d5a8","#639977"
atlas = Image.new("RGB",(1024,1024),navy)
pen = ImageDraw.Draw(atlas)
def disc(x,y,radius,c):
    pen.ellipse((x-radius,y-radius,x+radius,y+radius),fill=c)
def petal(x,y,a,l,w,c):
    pts=[]
    for i in range(24):
        t=i*tau/24
        u=.5*l*(1+cos(t))
        v=w*sin(t)*(.8+.2*cos(t))
        pts.append((x+u*cos(a)-v*sin(a),y+u*sin(a)+v*cos(a)))
    pen.polygon(pts,c,navy,width=2)
def star(x,y,radius,c):
    for j in range(8):
        petal(x,y,j*pi/4,radius,radius*.27,c)
    disc(x,y,radius*.32,ochre)
    disc(x,y,radius*.19,navy)
    disc(x,y,radius*.08,ivory)
for k in range(4):
    x,y=256+k%2*512,256+k//2*512
    for rad,c in [(254,ruby),(246,ochre),(239,navy),(211,ivory),(204,ruby),(192,[teal,ochre,navy,mint][k])]:
        pen.rectangle((x-rad,y-rad,x+rad,y+rad),c)
    for j in range(4):
        for i in range(14):
            a,b=(i-6.5)*32,224
            u=x+[a,-b,-a,b][j]
            v=y+[b,a,-b,-a][j]
            pen.polygon([(u-15,v),(u,v-13),(u+15,v),(u,v+13)],teal if i%2 else ruby,ochre,2)
            disc(u,v,5,ivory)
    if k==2:
        # Hand drawn ridge, snowfields, river, firs and sun.
        pen.rectangle((x-188,y-188,x+188,y+188),"#69a7b6")
        disc(x+95,y-109,45,"#efb64c")
        for u,h,w in [(-105,75,83),(102,82,86),(-7,160,139)]:
            pen.polygon([(x+u-w,y+48),(x+u,y-h),(x+u+w,y+48)],navy)
            pen.polygon([(x+u-w*.7,y+38),(x+u,y-h),(x+u+23,y+11),(x+u+4,y-35)],"#93acb4")
            pen.polygon([(x+u-w*.48,y-h*.34),(x+u,y-h),(x+u+w*.51,y-h*.31),(x+u+17,y-h*.54),(x+u+5,y-h*.41),(x+u-9,y-h*.63)],ivory)
        pen.rectangle((x-188,y+39,x+188,y+188),teal)
        pen.polygon([(x-188,y+21),(x+27,y+80),(x-91,y+110),(x+94,y+187),(x-188,y+187)],mint)
        pen.polygon([(x+188,y+3),(x+51,y+86),(x+188,y+165)],ochre)
        for u in [-144,-121,-100,142,164]:
            for j in range(4):
                h=y-33+j*29
                pen.polygon([(x+u,h),(x+u-9-j*3,h+55),(x+u+9+j*3,h+55)],navy)
    elif k==3:
        for j in range(-2,3):
            for i in range(-2,3):
                star(x+i*74,y+j*74,36,ruby if (i+j)%2 else ivory)
    else:
        for u in [-1,1]:
            for v in [-1,1]:
                star(x+148*u,y+148*v,45,ivory)
        for rad,c in [(163,navy),(154,ochre),(146,ruby),(127,ivory),(121,navy)]:
            disc(x,y,rad,c)
        for i in range(32):
            disc(x+137*cos(i*pi/16),y+137*sin(i*pi/16),5,ivory)
        for i in range(12):
            petal(x,y,i*pi/6,122,26,mint if i%2 else ochre)
        star(x,y,79,ruby if k else teal)
data=np.asarray(atlas).astype(float)
data*=np.clip(rng.normal(.96,.055,(1024,1024,1)),.6,1.05)
Image.fromarray(data.clip(0,255).astype("uint8")).save("build/enamel.jpg",quality=93)
art=bpy.data.images.load(str(Path("build/enamel.jpg").resolve()))

def panel(k,x,y,z,w,h,side=0):
    u=V((0,0,-side)) if side else V((1 if z>0 else -1,0,0))
    v=V((0,1,0))
    start=len(verts)
    pts=[(-1,-1),(1,-1),(1,1),(-1,1)]
    part("dededc",[V((x,y,z))+a*u*w/2+b*v*h/2 for a,b in pts],[(0,1,2,3)])
    metal[-1]=3
    for j,(a,b) in enumerate(pts):
        art_uv[start+j]=(.25+.5*(k%2)+a*.247,.75-.5*(k//2)+b*.247)

# Axle-centred tyres. One material, exposed half-shafts and lug nuts.
tube('64594e',(-.161,0,0),(.161,0,0),.285,14)
for i in [-1,1]:
    tube("938369",(i*.161,0,0),(i*.18,0,0),.224,10)
    tube(K,(i*.18,0,0),(i*.205,0,0),.102,6)
    for j in range(6):
        a=j*pi/3
        y,z=.147*cos(a),.147*sin(a)
        part(D,[(i*.181,y+dy,z+dz) for dy,dz in [(-.023,0),(0,-.023),(.023,0),(0,.023)]],[(0,1,2,3) if i>0 else (3,2,1,0)])
ring("332f2c",0,0,0,.402,.122,16,6,1.46)
save("heavy_tire",moving=True)
jade="307772"
gold="c48b3d"
red="963f38"
box(D,0,.79,0,1.86,.32,7.11)
box(jade,0,1.429,-2.585,2.29,.967,2.146,.132)
box(G,0,2.271,-2.527,2.163,.827,1.939,.093)
box(jade,0,2.725,-2.513,2.306,.154,2.152,.066)
box(D,0,1.438,-3.65,1.938,.317,.083,.03)
for j in range(5):
    box(S,0,1.329+j*.053,-3.701,1.334,.017,.022)
box(red,0,.733,-3.649,2.38,.34,.245,.046)
box("764034",0,2.29,1.152,2.35,2.36,5.107,.057)
for h in [1.13,1.45,2.38,3.26,3.48]:
    box(gold,0,h,1.152,2.417,.058,5.193)
for s in [-1,1]:
    for z in [-2.56,1.527,2.701]:
        tube(D,(-1,.51,z),(1,.51,z),.115)
        arch(s*1.145,.524,z,.569)
    for z in [-3.464,-2.43,-1.581]:
        box(jade,s*1.071,2.264,z,.087,.851,.098,.022)
    tube(K,(s*1.072,2.32,-3.45),(s*1.351,2.27,-3.03),.027)
    box(K,s*.514,2.111,-1.891,.58,.71,.18,.05)
    box(S,s*.991,2.323,-3.518,.029,.705,.028)
    tube(K,(s*1.05,2.56,-3.403),(s*1.351,2.58,-3.03),.027)
    box(gold,s*1.351,2.408,-3.03,.223,.404,.112,.042)
    box(D,s*.849,1.178,-3.647,.493,.191,.146,.036)
    for i in range(2):
        tube("c6c1a9",(s*(.742+.196*i),1.18,-3.697),(s*(.742+.196*i),1.18,-3.733),.078,12)
    for h,c in [(1.55,red),(1.65,gold),(1.73,"c4b485")]:
        box(c,0,h,-3.66,2.073,.069,.017)
        box(c,s*1.147,h,-2.54,.014,.069,1.935)
    box(K,s*1.055,.736,-1.698,.287,.192,.416)
    box("75614a",s*1.065,.72,-.279,.318,.762,2.069)
    panel(3,s*1.23,.728,-.284,2.063,.728,s)
    panel(0,s*1.153,1.341,-1.982,.574,.461,s)
    for i in range(7):
        z=-1.069+i*.742
        for j,h in enumerate([1.289,1.924,2.808,3.375]):
            panel(3 if j in [0,3] else (i+j)%3,s*1.186,h,z,.681,.216 if j in [0,3] else .79,s)
        box(red,s*1.198,2.28,z-.366,.08,2.233,.072)
        for h in [1.458,2.392,3.264]:
            box(S,s*1.244,h,z-.366,.02,.082,.082)
    box(red,s*1.19,2.28,3.71,.08,2.233,.072)
    box(D,s*1.012,.519,3.381,.41,.597,.044)
    box(B,s*.868,1.019,3.717,.289,.123,.049)
    for i in range(3):
        panel(i,s*1.184,3.263,-3.18+i*.713,.674,.763,s)
box(red,0,3.24,-2.454,2.338,.965,2.182,.065)
for h in [2.792,3.739]:
    box(gold,0,h,-2.439,2.405,.067,2.29)
for i in range(5):
    x=(i-2)*.455
    panel(i%2,x,3.246,-3.555,.443,.791)
    panel(3,x,.739,-3.782,.439,.279)
    panel(1,x,1.354,3.722,.446,.376)
    panel(0,x,3.192,3.722,.446,.384)
panel(2,0,2.327,3.723,2.285,1.417)
for j in range(17):
    x=(j-8)*.136
    y=3.795+.241*cos(x*1.4)
    box(red,x,(3.75+y)/2,-3.487,.139,y-3.75,.126)
    box(gold,x,y,-3.485,.144,.053,.132)
    box(S,x,y-.061,-3.558,.041,.041,.028)
    tube("77695a",(x,.6,-3.751),(x,.386,-3.766),.012,4)
    box(gold,x,.383,-3.766,.044,.053,.03)
    box(S,x,2.731,-3.555,.031,.066,.029)
plate(-3.812,.715)
plate(3.739,1.027)
save("lorry",moving=True)
