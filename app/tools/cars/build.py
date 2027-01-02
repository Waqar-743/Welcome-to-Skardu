"""Blender 4.5, run on Colab using build.ps1. Geometry stays Y-up throughout."""
import bmesh, json, math, subprocess, shutil, numpy as np
from mathutils import Vector, Matrix
from math import pi, sin, cos, tau

paint,ivory,navy,rubber,alloy,steel,red,clear,amber,seat,olive,glass,plate,tag,bonnet,dial,needle,hand,arm,rim,head,chrome,brake,reverse,led,canvas,spoke,tip=range(28)
specs=dict(jeep=(.86,1.96,1.86,1.19,1.19,.75,.39),wagon=(.96,2.38,1.92,1.43,1.42,.81,.41),pickup=(.93,2.55,1.84,1.52,1.55,.79,.41),compact=(.78,1.72,1.68,1.08,1.08,.67,.34))
models={}
def vert(p,n,k,uv=(.5,.5),rgb=None):
    u,v=uv
    if rgb is None:
        ao=min(1,max(.42,.59+p.y*.39)) if group!='wheel' else .92
        rgb=(ao,)*3
    return [round(float(x),4) for x in (*p,*n,((k%8)+.025+.95*u)/8,((k//8)+.025+.95*v)/8,*rgb)]
def face(k,pts,uv=None,ns=None):
    p=list(map(Vector,pts))
    n=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
    vs=[vert(x,ns[i] if ns else n,k,uv[i] if uv else ((i in [1,2]),(i<2))) for i,x in enumerate(p)]
    target=parts[('glass' if k==glass else group)+str(lod)]
    for i in range(2,len(vs)): target.extend([vs[0],vs[i-1],vs[i]])
def box(k,x,y,z,w,h,d,b=0,rot=0):
    bm=bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts: v.co=Vector((v.co.x*w,v.co.y*h,v.co.z*d))
    if b and (not lod or (lod==1 and b>=.055)):
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(b,min(w,h,d)*.48),segments=2 if b>=.04 and not lod else 1,affect='EDGES')
    bm.normal_update()
    m=Matrix.Rotation(rot,3,'X')
    for f in bm.faces:
        pts=[m@v.co+Vector((x,y,z)) for v in f.verts]
        ax=max(range(3),key=lambda a:abs(f.normal[a]))
        uv=[(.5+(v.co.z/d if ax==0 else v.co.x/w),.5-(v.co.z/d if ax==1 else v.co.y/h)) for v in f.verts]
        face(k,pts,uv,[m@v.normal if b and len(f.verts)<=4 and abs(f.normal[ax])<.999 else m@f.normal for v in f.verts])
    bm.free()
def tube(k,a,b,r,n=8,r2=None,cap=True):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.orthogonal().normalized()
    v=axis.cross(u)
    n=max(4,n//(1+lod))
    ns=[cos(i*tau/n)*u+sin(i*tau/n)*v for i in range(n)]
    p=[a+r*s for s in ns]; q=[b+(r2 or r)*s for s in ns]
    for i in range(n): face(k,[p[i-1],p[i],q[i],q[i-1]],ns=[ns[i-1],ns[i],ns[i],ns[i-1]])
    if cap: face(k,p[::-1]); face(k,q)
def line(k,points,r,n=8):
    for a,b in zip(points,points[1:]): tube(k,a,b,r,n,cap=False)
def tyre(spare=False):
    # Radial profile includes shoulder radius, sidewall bulge and recessed dish.
    def point(x,y,z): return (-z,y+1.14,B+.158+x) if spare else (x,y,z)
    def ring(k,a,b,r,n): tube(k,point(a,0,0),point(b,0,0),r,n)
    n=[32,18,10][lod]
    profile=[(-.122,.53),(-.146,.73),(-.13,.91),(-.105,.966),(.105,.966),(.13,.91),(.146,.73),(.122,.53)] if not lod else [(-.127,.5),(-.127,.98),(.127,.98),(.127,.5)]
    for i in range(n):
        a,b=tau*i/n,tau*(i+1)/n
        def p(x,r,t):return point(x,R*r*cos(t),R*r*sin(t))
        for j,((x,r),(y,s)) in enumerate(zip(profile,profile[1:])):
            face(rubber,[p(x,r,a),p(x,r,b),p(y,s,b),p(y,s,a)])
        if not lod:
            for side in [-1,1]:
                a0=a+.012; a1=b-.042
                def pad(t,r,q):return p(side*q,r,t+q*.44*side)
                top=[pad(a0,1,0),pad(a1,1,0),pad(a1,1,.123),pad(a0,1,.123)]
                bot=[pad(a0,.94,0),pad(a1,.94,0),pad(a1,.94,.123),pad(a0,.94,.123)]
                face(rubber,top[::side])
                for j2 in (0,1,2):face(rubber,[bot[j2],bot[j2+1],top[j2+1],top[j2]][::side])
    ring(alloy,-.124,.124,R*.55,32)
    if lod==2:return
    ring(steel,.124,.126,R*.48,32)
    ring(alloy,.126,.148,R*.21,20)
    for i in range(8):
        a=tau*i/8
        tube(spoke,p(.136,.17,a),p(.136,.48,a+.09),.024,6,.034,False)
        if not lod:tube(chrome,p(.148,.15,a),p(.16,.15,a),.011,6)
    ring(navy,.148,.161,.033,12)
def cockpit():
    sy=H/1.86
    for s in [-1,1]:
        x=.39*s
        box(seat,x,.756*sy,.22,.52,.18,.53,.065)
        box(seat,x,1.13*sy,.49,.49,.75*sy,.15,.07,.13)
        box(rubber,x,1.47*sy,.532,.29,.26,.13,.06)
        if not lod:
            for q in [-1,1]:
                box(red,x+.093*q,1.17*sy,.404,.063,.52,.022,.008,.13)
                box(navy,x+.212*q,1.11*sy,.389,.096,.46,.188,.042,.13)
    box(seat,0,1.09*sy,-.485,W*1.75,.31,.34,.052)
    if lod:
        box(canvas,.39,1.22*sy,.28,.42,.49,.28,.068)
        tube(ivory,(.39,1.405*sy,.265),(.39,1.67*sy,.265),.152,22,.106)
        box(navy,.39,1.56*sy,.144,.23,.08,.06)
        return
    for x,r in [(.286,.089),(.486,.089),(.106,.051),(.663,.048)]:
        y=1.16*sy
        tube(chrome,(x,y,-.33),(x,y,-.298),r,32)
        tube(dial,(x,y,-.298),(x,y,-.29),r*.94,32)
        for i in range(23):
            a=-2.35+i*.213
            tube(ivory if i<19 else red,(x+sin(a)*r*.73,y+cos(a)*r*.73,-.285),(x+sin(a)*r*.91,y+cos(a)*r*.91,-.285),.0022,4,cap=False)
        if r>.08: tube(needle,(x,y,-.28),(x,y+.067,-.28),.004,6)
    for i in range(6):box([red,ivory,amber][i%3],-.05-i*.07,1.04*sy,-.305,.04,.029,.03,.005)
    def steering(a,r):return (.39+sin(a)*r,(1.15+cos(a)*r)*sy,-.125-.22*cos(a)*r)
    line(rim,[steering(i*tau/32,.176) for i in range(33)],.018)
    for a in [-pi/2,pi/2,pi]: tube(rim,steering(a,0),steering(a,.176),.018)
    tube(rim,(.39,1.15*sy,-.315),(.39,1.15*sy,-.088),.054,14)
    for s in [-1,1]:
        a=steering(s*1.34,.176)
        tube(arm,(.39+s*.222,1.028*sy,.203),a,.066,12,.046)
        tube(hand,(a[0],a[1]-.05,a[2]),(a[0],a[1]+.055,a[2]),.047,12,.036)
    # Source generator uses clockwise faces, with the head first.
    for tri in np.fromfile('pilot.dat','<f4').reshape(-1,3,15):
        for v in tri[::-1]:
            p=Vector(v[:3]);p.y*=sy
            parts['body0'].append([round(float(a),5) for a in (*p,*v[3:6],v[10],.5+v[11]*.5,*np.clip(v[6:9],0,1)**2.2)])
def build():
    global group
    group='wheel';tyre()
    group='body'
    jeep=name=='jeep';pickup=name=='pickup'; compact=name=='compact'
    sy=H/1.86; belt=1.21*sy; roof=H-.062; cab=.735 if pickup else B-.08
    arch=R+.105; f=-L+.12
    box(steel,0,.45,0,T*1.47,.22,2*L-.35,.045)
    box(navy,0,.715,0,2*T-.376,.52,2*L-.36,.055)
    box(paint,0,(belt+.875)*.5,(B+f)*.5,2*W-.12,belt-.875,B-f,.075)
    # Panelled tub, separate doors and a crowned bonnet.
    box(bonnet,0,belt-.045,(f-.56)/2,2*W-.155,.146,-.56-f,.067,-.045)
    box(paint,0,.844,f+.045,2*W-.12,.562,.158,.056)
    box(paint,0,.848,B-.052,2*W-.116,.645,.134,.045)
    for s in [-1,1]:
        x=s*(W-.078)
        left=-F+arch;right=A-arch
        box(navy,x,.744,(left+right)/2,.12,.573,right-left,.026)
        box(paint,x,.906,(left+right)/2,.138,.47,right-left-.019,.027)
        box(ivory,x+s*.069,.784,(left+right)/2,.009,.058,right-left-.023)
        box(navy,x,.535,0,.228,.108,right-left,.034)
        if not lod:
            box(steel,x+s*.076,1.075,.369,.044,.046,.164,.015)
            box(navy,x+s*.073,.896,.538,.009,.423,.012)
        for z in (-F,A):
            arc=[(x,R,z-arch)]+[(x,R+arch*sin(i*pi/12),z-arch*cos(i*pi/12)) for i in range(0,13,[1,2,3][lod])]
            for (_,y0,z0),(_,y1,z1) in zip(arc[1:],arc[2:]):
                def section(y,z):
                    t=(y-R)/arch;u=(z-zc)/arch
                    return [(s*(W-.036),max(y,.55),z),(s*(W-.036),belt-.065,z),(s*W,y,z),(s*(W-.275),y,z),(s*W,y+.064*t,z+.064*u)]
                zc=z
                a=section(y0,z0);b=section(y1,z1)
                for k,i,j in [(paint,0,1),(rubber,2,3),(navy,4,2),(navy,0,4)]:
                    face(k,[a[i],a[j],b[j],b[i]][::s])
            if lod<2:
                box(rubber,x,.362,z+arch,.249,.37,.036)
                tube(steel,(0,.351,z),(s*T,R,z),.062)
                tube(amber,(s*(T-.18),.39,z),(s*(T-.28),.83,z),.036)
                if not lod:
                    line(steel,[(s*(T-.2)+.066*sin(i*.93),.432+i*.008,z+.066*cos(i*.93)) for i in range(40)],.01,5)
        # competition card and name strip, orientation follows viewing side
        for k,y,w,h in [(plate,.932,.459,.326),(tag,1.135,.644,.078)]:
            face(k,[(s*(W-.004),y+j*h/2,-s*i*w/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]])
        side=W-.115
        base=(s*side,belt,-.604); top=(s*(side-.048),roof,-.301)
        line(navy,[base,top,(top[0],roof,cab),(s*side,belt,cab+.034)],.046,10)
        if not jeep:
            face(glass,[base,top,(top[0],roof,cab),(s*side,belt,cab+.034)][::s])
            for z in [.56] if pickup or compact else [.56,1.35]:
                tube(paint,(s*side,belt,z),(top[0],roof,z),.048)
        else:
            line(steel,[(s*side,belt,.681),(top[0],roof,.681),(s*side,belt,cab)],.041)
        if lod<2:
            tube(steel,base,(s*(W+.049),belt+.142,-.535),.023)
            box(navy,s*(W+.068),belt+.18,-.535,.192,.134,.104,.045)
            box(chrome,s*(W+.068),belt+.18,-.479,.156,.103,.015,.007)
            box(brake,s*(W-.186),.908,B+.032,.176,.235,.05,.023)
            box(reverse,s*(W-.186),.833,B+.061,.132,.047,.01)
            box(amber,s*(W-.186),.999,B+.061,.135,.038,.012)
            for z in [B+.113,-L+.034]:
                line(red,[(s*.52,.523,z),(s*.52,.379,z),(s*.399,.379,z),(s*.399,.523,z)],.021)
        if jeep or compact:
            for k,r,d in [(navy,.151,.036),(chrome,.129,.061),(led,.107,.074)]:
                tube(k,(s*(W-.246),.94,f),(s*(W-.246),.94,f-d),r,24)
        else:
            box(led,s*(W-.264),.953,f-.047,.32,.146,.073,.025)
        box(amber,s*(W-.138),.737,f-.045,.103,.061,.053)
    face(glass,[(-side,belt,-.604),(-side+.048,roof,-.301),(side-.048,roof,-.301),(side,belt,-.604)])
    if not jeep:
        box(ivory,0,roof,(-.334+cab)/2,2*side,.122,cab+.432,.058)
        face(glass,[(-side,belt,cab+.034),(side,belt,cab+.034),(side-.048,roof,cab),(-side+.048,roof,cab)])
    for z in [-.301,.68,cab]:tube(navy,(-side+.048,roof,z),(side-.048,roof,z),.046)
    box(navy,0,belt,-.604,2*side,.062,.081,.018)
    box(navy,0,.928,f-.048,W*1.05,.364,.038,.018)
    if lod<2:
        for i in range(6):box(alloy if i==4 else steel,0,.793+i*.054,f-.071,W,.014,.022)
        line(steel,[(-side,belt,-.641),(-side,roof-.12,-.39),(-side,roof-.12,-.513)],.049,12)
        box(navy,-side,roof-.09,-.526,.145,.12,.174,.032)
        if name=='wagon':
            for s in [-1,1]:line(steel,[(s*.55,roof,.01),(s*.55,H,.09),(s*.55,H,cab-.19),(s*.55,roof,cab-.09)],.025)
        if pickup:
            box(rubber,0,belt+.003,(cab+B)/2,W*1.65,.018,B-cab)
            for s in [-1,1]:line(steel,[(s*.64,belt,1.37),(s*.64,roof-.04,cab+.103),(-s*.64,roof-.04,cab+.103)],.034)
    for z in [-L+.083,B+.075]:box(steel,0,.553,z,2*W,.193,.166,.052)
    if lod<2:
        box(olive,-.463,.962,B+.142,.283,.54,.19,.039)
        for s in [-1,1]:
            tube(olive,(-.463+s*.104,.745,B+.242),(-.463-s*.104,1.154,B+.242),.018)
            box(steel,-.463+s*.102,.959,B+.247,.025,.543,.014)
        line(olive,[(-.548,1.207,B+.144),(-.548,1.29,B+.144),(-.39,1.29,B+.144),(-.39,1.207,B+.144)],.019)
        tube(tip,(.56,.411,B-.23),(.56,.411,B+.21),.048,12)
    face(tag,[(-.379,.49,B+.163),(.379,.49,B+.163),(.379,.61,B+.163),(-.379,.61,B+.163)])
    tyre(True)
    if lod<2:cockpit()
    elif jeep: box(seat,.39,1.34,.27,.32,.534,.263)
for name,(W,L,H,F,A,T,R) in specs.items():
    B=L-.324
    parts=models[name]={}
    for lod in range(3):
        for g in ['wheel','body','glass']:parts[g+str(lod)]=[]
        build()
        counts=[len(parts[g+str(lod)])//3 for g in ['body','wheel','glass']]
        print(name,lod,counts,counts[0]+4*counts[1]+counts[2],flush=True)
json.dump(models,open('mesh.json','w'))
shutil.copyfile('meshopt_encoder.js','encoder.mjs')
subprocess.run('curl -fsSL https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz | tar xJ --strip-components=2 node-v22.14.0-linux-x64/bin/node',shell=True,check=True)
subprocess.run(['./node','pack.mjs'],check=True)




