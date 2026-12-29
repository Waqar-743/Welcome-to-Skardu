"""From the checkout root run model.py (numpy, Pillow, scipy, fast-simplification)
then Godot --headless --path game --import and -s ../tools/assets/people/pack.gd.
The cut lines and pin heights follow the Blender fitting study in drape.py."""
from pathlib import Path
import urllib.request,struct,sys
from math import *
import numpy as np
import fast_simplification as fs
from scipy.spatial import cKDTree
import textiles,portrait

Path('build').mkdir(exist_ok=True)
src=Path('build/base.obj')
if not src.exists():
    urllib.request.urlretrieve('https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/3dobjs/base.obj',src)
V=[]; UV=[]; F=[]; U=[]
for line in src.read_text().splitlines():
    if line.startswith('g helper'):break
    if line.startswith('v '): V.append(list(map(float,line.split()[1:])))
    if line.startswith('vt '): UV.append(list(map(float,line.split()[1:3])))
    if line.startswith('f '):
        f=[tuple(int(i)-1 for i in x.split('/')[:2]) for x in line.split()[1:]]
        for j in range(2,len(f)):
            a,b=zip(f[0],f[j-1],f[j])
            F.append(a);U.append(b)
V=np.array(V); F=np.array(F);U=np.array(U);UV=np.array(UV);UV[:,1]=1-UV[:,1]
head=((V[F,1]>5.52)&((V[F,1]>6.05)|(abs(V[F,0])<.53))).all(1)

out=Path('game/props/characters')
if '--geometry' not in sys.argv: textiles.bake(out)
if '--geometry' not in sys.argv: portrait.bake(out,V*[106,106,-106]+[0,850,46],F[head],UV[U[head]])

def simplify(v,f,n):
    ids,idx=np.unique(f.flatten(),return_inverse=True)
    return fs.simplify(v[ids],idx.reshape(-1,3).astype('int32'),target_count=n)

def emit(v,f,c,b,uv=None):
    start=len(P)
    for k,(x,y,z) in enumerate(v):
        color=c(x,y,z) if callable(c) else c
        a,d,t=b(x,y,z) if callable(b) else (b,0,0)
        P.append([x,y,z,*[int(color[k:k+2],16)/255 for k in (0,2,4)],a,d,min(1,max(0,t)),*(uv[k] if uv is not None else (-1,-1))])
        assert 0 <= a < 13 and 0 <= d < 13
    pieces.append((start,len(P),len(T),len(T)+len(f)))
    T.extend(np.array(f)+start)

def trunk(x,y,z):return (0,1,(y-.94)/.26)
def skirt(x,y,z):
    if y>.92:return trunk(x,y,z)
    if y<.665 and abs(x)<.074:
        return 3,7,.5+.5*sin(x*pi/.148)
    return 0,3 if x<0 else 7,min(.98,(.92-y)*3.7)

def loft(rows,color,bone,n,tile=-1,open_front=False,cap=False):
    # rows: height, radii X/Z, centre X/Z, optional opening angle
    n=round(n*1.64) if tile>=0 else n
    if tile in (0,3,5):
        y,w,d,x,z,*gap=rows[0]
        rows=[(y+.006,w-.004,d-.004,x,z,*gap),(y,w-.004,d-.004,x,z,*gap)]+rows
    v=[];f=[];uv=[]
    u=np.linspace(0.,1.,n+1)
    for j,(y,w,d,x,z,*gap) in enumerate(rows):
        cut=gap[0] if gap else 0
        angle=(tau-2*cut)*(u-.5)+(pi if open_front else 0.)
        r=textiles.sculpt(tile,u,y)*(.94 if tile in (2,3) else .68) if tile>=0 else np.zeros_like(u)
        for i,a in enumerate(angle):
            px=x-(w+r[i])*sin(a)
            pz=z-(d+r[i])*cos(a)
            py=y
            if tile==0 and y<.77:
                py+=(.77-y)*(.048*cos(2*a)+.029*sin(5*a)+.047*sin(3*a))
                # Cut the side vents high enough to clear the moving thigh.
                py+=.074*exp(-((abs(a)-pi/2)/.19)**2)*max(0,(.74-y)/.24)
            if tile in (0,2,3) and y>1.30:
                # Collarbones sit above the outer shoulder seam.
                py-=.035*min(1,(y-1.3)/.09)*min(1,(abs(px)/.224)**1.6)
            if tile==1:
                # Narrow over the instep so the shoe and its heel show.
                scale=.73+.18*min(1,max(0,(y-.14)/.25))
                px=x+(px-x)*scale
                pz=z+(pz-z)*scale
                py+=.014*sin(3*a+7*y)*exp(-((y-.19)/.1)**2)
                # A long shallow fold over the calf, breaking at the cuff.
                pz+=.002*cos(3*a+6*y)*exp(-((y-.34)/.21)**2)
            if tile==3:
                pz+=.011*max(0,cos(a))*exp(-((y-1.31)/.09)**2)
                if hero:
                    # Ease the back over the blades then taper below them.
                    pz+=.011*max(0,cos(a))*exp(-((abs(px)-.081)/.043)**2-((y-1.31)/.11)**2)
                    px*=1-.035*exp(-((y-1.10)/.089)**2)
                    if y<1.02:
                        py+=.026*exp(-(px/.022)**2)*max(cos(a),0)*(1.02-y)/.06
            if tile==4:
                py+=px*(.12 if style==1 else -.08)+.0018*sin(a*3)*min(1,w/.073)
            if tile==5:
                py-=.042*(1-u[i])*max(0,1.62-y)
                pz-=.006*cos(11*a+6*y)
                py-=max(0,1.45-y)*(.19+.42*max(0,-cos(a)))
            if tile==3 and j<4:
                py+=.013*sin(3*a+.2)
            v.append([px,py,pz])
            uv.append(textiles.uv(tile,u[i],y) if tile>=0 else (-1,-1))
            if j and i:
                k=len(v)-1
                f.extend([[k-n-2,k-n-1,k],[k-n-2,k,k-1]])
    if cap:
        for i in range(1,n-1):
            k=len(v)-n-1
            f.extend([[0,i+1,i],[k,k+i,k+i+1]])
    if open_front:
        for side in [0,n]:
            for j in range(len(rows)):
                k=side+j*(n+1)
                x,y,z=v[k]
                v.append([x*.972,y,z+.005])
                uv.append(uv[k])
                l=len(v)-1
                if j:f.extend([[k-n-1,k,l],[k-n-1,l,l-1]])
    emit(v,f,color,bone,uv)

def body(rows,c,b,n,tile,front=False,cap=False):
    loft([(y,w,d,0,0,*gap) for y,w,d,*gap in rows],c,b,n,tile,front,cap)

head=F[head]
hand=F[((V[F,0]>3.65)&(V[F,1]<2.78)&(V[F,2]>1.48)).all(1)]
for style in range(9):
    hero=style==0
    woman=style in (5,6,8)
    pieces=[]
    P=[];T=[]
    cloth='ffffff'
    vest=['70584a','494643','6d6054','374453','544b40','87264b','176e70','762635','684578'][style]
    skin=['af8165','a3765c','bd8867','92694f','ab795c','c89274','ac785e','be8c71','a57257'][style]
    # Keep the socket rim, ears and lips. Fit before changing facial landmarks.
    v,f=simplify(V,head,5750)
    v=v*[.106,.106,-.106]+[0,.85,.046]
    uv=portrait.project(v*1000)
    uv=(uv+[style%3,style//3])/3+[2,0]
    width=[1.06,1.095,.99,1.01,1.075,.975,1.015,1.125,1.075][style]
    jaw=[.115,.04,.16,.06,.18,.016,-.04,.002,.075][style]
    chin=[-.003,.003,-.005,.002,-.002,.007,.005,.014,.006][style]
    nose=[.001,-.005,-.003,.004,-.002,.003,.002,.008,.003][style]
    def morph(v):
        x,y,z=v.T
        lower=np.clip((1.595-y)*13,0,1)
        front=np.clip((-z-.041)*20,0,1)
        v[:,0]=x*width*(1+jaw*lower)
        v[:,2]=z+front*(nose*np.exp(-(x/.022)**2-((y-1.586)/.021)**2)-.005*lower)
        v[:,1]=y+chin*lower
        v[:,0]*=1-.115*np.clip((1.526-y)/.057,0,1)
        v[:,2]-=.038*np.clip((1.524-y)/.069,0,1)*np.clip((z-.012)/.045,0,1)
        # The source head is cut along an irregular loop. Tuck the cut
        # inside the shirt, with the nape widening into the trapezius.
        seam=np.clip((1.522-y)/.047,0,1)
        v[:,1]-=.025*seam
        v[:,2]=z*(1-.19*seam)
        v[:,0]*=1-.24*seam
        # Cheekbone projection, nasal width, eyelid slope and lip fullness.
        cheek=np.exp(-((np.abs(x)-.049)/.024)**2-((y-1.593)/.027)**2)
        v[:,2]+=front*cheek*np.array([-.001,.002,.004,-.002,-.005,-.003,.002,-.003,.003])[style]
        v[:,0]*=1+np.exp(-(x/.022)**2-((y-1.585)/.020)**2)*[.08,.16,-.035,.17,.18,.04,-.10,-.04,.12][style]
        v[:,2]+=front*np.exp(-(x/.025)**2-((y-1.548)/.014)**2)*[.0,.003,-.001,-.002,.001,.001,-.002,-.001,.002][style]
        return v
    morph(v)
    if style in (3,7):
        # Thicken the existing scalp, keeping the silhouette continuous
        # across the temples. Comb the ridges away from the parting.
        x,y,z=v.T
        grow=np.clip((y-1.67+.024*np.clip((z+.1)*10,0,1))/.045,0,1)
        lock=.003*np.cos(476*x+71*z+np.sin(113*z))
        v[:,1]+=grow*(.008+lock-.028*x)
        v[:,2]-=grow*(.004+lock)
        v[:,0]+=grow*(.006*np.sign(x)+.004)
    # The back is cut on the centre line. Duplicate vertices on both sides
    # to keep interpolation entirely inside the current atlas cell.
    extra={}
    uv=list(uv)
    for tri in f:
        if np.ptp([uv[k][0] for k in tri])>.165:
            for l,k in enumerate(tri):
                if uv[k][0] < 2+(style%3+.5)/3:
                    if k not in extra:
                        extra[k]=len(uv)
                        uv.append((2+(.979+style%3)/3,uv[k][1]))
                    tri[l]=extra[k]
    if extra:v=np.vstack([v,v[list(extra)]])
    emit(v,f[:,::-1],skin,lambda x,y,z:(1,2,(y-1.439)/.069),uv)
    # Root tapered locks directly on the fitted head. The atlas underneath
    # supplies density, keeping individual strands sparse enough for WebGL.
    groom=np.random.default_rng(271+style)
    hair=[]; faces=[]
    for tri in v[f]:
        x,y,z=tri.mean(axis=0)
        u=(abs(x)/width-.033)/.014
        brow=1.636+.00225*cos(u*1.64)-.0017*u+.001*(style%3)
        if z<-.073 and abs(u)<1.48 and abs(y-brow)<.0037:
            count=3
            delta=np.array([copysign(.003,x),.001-.001*u,-.0004])
            lateral=np.array([0,.00035,0])
        elif not woman and .012<z and 1.531+.013*(abs(x)/.079)**2<y<1.675 and abs(x)<.078:
            count=2
            delta=np.array([-.002+.0015*sin(147*x),-.010-.004*cos(73*x),.0015])
            lateral=np.array([.002,0,0])
        elif style in (0,2,3,4) and z<-.064 and 1.502<y<1.529+.53*abs(x) and abs(x)<.061:
            count=1
            delta=np.array([-.02*x,-.0026,-.0005])
            lateral=np.array([.00035,0,0])
        else: continue
        for _ in range(count):
            p=groom.dirichlet((1,1,1))@tri
            p+=np.array([p[0],0,p[2]])*.009
            k=len(hair)
            hair.extend([p-lateral,p+lateral,p+delta*groom.uniform(.6,1.35)+groom.normal(0,.0005,3)])
            faces.append([k,k+1,k+2])
    if hair:
        palette=['483832','352822','261f1d','50403a'] if style not in (1,8) else ['796e62','5a524a','4e4640','95887c']
        def hair_colour(x,y,z):
            if z<-.073 and y>1.615 and style in (1,8):
                return groom.choice(['493b33','4c423c','554839'])
            return groom.choice(palette)
        emit(hair,faces,hair_colour,2)

    # Curved sclera behind the original orbital rim. UV encodes physical
    # cornea coordinates in mm, so the iris moves independently of the lids.
    for s in (-1,1):
        eye=[]; iris=[]; faces=[]
        n=18
        for j in range(9):
            for i in range(n+1):
                u=2*i/n-1
                x=.0137*u-.00065
                y=(j-4)*.00116*max(0,1-u*u)**.72+.00075*u+.0002
                z=-.10335+.158*x+27*x*x+40*y*y
                eye.append([s*(x+.033)*width,1.622+y,z])
                iris.append([4.5+s*(x+.00095)*26,.5-(y-.0011)*26])
                a=len(eye)-1
                if i and j:
                    faces.extend([[a-n-2,a,a-n-1][::s],[a-n-2,a-1,a][::s]])
        emit(eye,faces,skin,2,iris)
        lash=[]; faces=[]
        for i in range(23):
            u=i/11-1
            x=.0324+.0138*u
            y=1.622+u*.0007+.00475*max(0,1-u**2)**.72
            z=-.1041+.155*(x-.033)+24*(x-.033)**2
            lash.extend([[s*x*width,y,z],[s*x*width,y+.0012,z-.0017]])
            if i:
                k=i*2
                faces.extend([[k-2,k,k+1],[k-2,k+1,k-1]])
        emit(lash,faces,'32221f',2)
        lashes=[]; faces=[]
        for i in range(3,22):
            p=np.array(lash[2*i+1])
            length=.002+.002*i/22
            k=len(lashes)
            lashes.extend([p,p+[s*.00068,0,0],p+[s*.0015,length*.41,-length]])
            faces.append([k,k+1,k+2])
        emit(lashes,faces,'30201a',2)
    # Close-cut beards follow the jaw instead of a separate solid chin.
    # Fine tapered strands soften the silhouette in profile.
    if style in (1,3,4):
        rng=np.random.default_rng(810+style)
        hair=[];faces=[]
        for i in range(1100):
            a=rng.uniform(-1.32,1.32)
            x=.056*sin(a)
            y=1.513+.034*abs(a)**1.8+rng.uniform(0,.014)
            z=-.112+.072*(1-cos(a))+rng.normal(0,.0018)
            length=rng.uniform(.006,.021 if style==1 else .014)
            k=len(hair)
            hair.extend([[x-.00067,y,z],[x+.00067,y,z],[x*.92+rng.normal(0,.003),y-length,z+.008]])
            faces.append([k,k+1,k+2])
        emit(morph(np.array(hair)),faces,lambda x,y,z:rng.choice(['695f57','4c4947','867e71'] if style==1 else ['342723','2b2120','45362d']),2)
    waistcoat=style not in (4,5,6,8)
    body([(.507,.229,.154),(.521,.228,.155),(.536,.227,.156),(.622,.225,.161),(.682,.222,.163),(.727,.221,.164),(.83,.208,.15),(.925,.199,.141),
          (.978,.184,.13),(1.043,.17,.12),(1.122,.166,.118),(1.22,.178,.125),(1.315,.182 if waistcoat else .191,.121),
          (1.381,.163 if waistcoat else .199,.105),(1.42,.133 if waistcoat else .156,.079),(1.444,.068,.062),(1.448,.052,.048)],cloth,skirt,26,0)
    body([(1.404,.086,.079,.04),(1.444,.073,.072,.09),(1.458,.07,.071,.20),
          (1.459,.066,.067,.20)],cloth,1,24,-1,True)
    # Widen into the shirt opening below its upper edge, then taper
    # into the jaw. The neck and head share their weights at the join.
    body([(1.414,.077,.072),(1.438,.071,.068),(1.448,.066,.065),(1.461,.062,.061),
          (1.485,.057,.058),(1.502,.056,.055),(1.527,.049,.049)],
         skin,lambda x,y,z:(1,2,(y-1.439)/.069),32,-1,cap=True)
    body([(1.445,.08,.076),(1.446,.058,.057)],'645344',1,28,-1)
    if hero:
        # Folded stand collar with a relieved front and a narrow top seam.
        body([(1.422,.094,.088,.71),(1.447,.085,.085,.82),(1.467,.078,.078,.98),
              (1.471,.077,.077,1.),(1.473,.072,.073,1.),(1.47,.07,.071,1.)],
             vest,1,26,-1,True)
        body([(1.465,.079,.079,.98),(1.467,.079,.079,.98)],'937b62',1,26,-1,True)
    if not woman and style not in (3,7):
        body([(1.666,.084,.105),(1.667,.092,.114),(1.67,.095,.117),(1.678,.097,.12),
              (1.684,.096,.119),(1.69,.093,.117),(1.692,.09,.113),(1.693,.088,.111),
              (1.696,.097,.119),(1.701,.102,.122),(1.707,.103,.123),(1.714,.1,.12),
              (1.728,.086,.107),(1.741,.069,.088),(1.75,.033,.042),(1.752,.004,.005)],
             '826d58' if style!=1 else 'b2a696',2,20,4,cap=True)
        for p in P[pieces[-1][0]:]:
            p[2]=p[2]*.956-.014
            p[0]*=.965
            p[0]+=(p[1]-1.694)*.25
            p[1]=1.66+(p[1]-1.66)*.94
            if hero:
                p[1]-=.007*max(0,min(1,(p[1]-1.704)/.045))
                p[1]+=.0013*sin(58*p[0]+27*p[2])
    # The shirt has a closed front placket under the waistcoat.
    placket=[(1.159,-.123),(1.224,-.13),(1.31,-.126),(1.38,-.111),(1.426,-.079),(1.448,-.071)]
    tape=[]; seams=[]
    for j,(y,z) in enumerate(placket):
        tape.extend([[-.013,y,z],[.012,y,z],[.015,y,z+.002]])
        if j:
            for k in (3*j,3*j+1):
                seams.extend([[k-3,k,k+1],[k-3,k+1,k-2]])
    emit(tape,seams,cloth,1)
    for y,z in placket[1:-1]:
        loft([(y-.004,.0045,.002,0,z-.001),(y+.004,.0045,.002,0,z-.001)],'aa926e',1,7,cap=True)
    if waistcoat:
        body([(.964,.202,.15,.006),(.985,.202,.15,.006),(1.022,.197,.148,.006),(1.043,.194,.147,.006),(1.075,.189,.144,.006),(1.104,.189,.143,.006),
              (1.18,.19,.146,.006),(1.264,.207,.15,.006),(1.346,.207,.137,.21),(1.39,.181,.117,.31),(1.405,.17,.112,.425),
              (1.421,.149,.101,.56),(1.435,.121,.092,.71),(1.452,.077,.08,1.05)],vest,trunk,26,3,True)
        # A two-piece back cinch follows the waist, with a narrow brass slide.
        for side in (-1,1):
            strip=[];faces=[]
            for i in range(14):
                x=side*(i*.0105-.005)
                y=1.072+.018*(x/.14)**2
                z=.154*sqrt(1-(x/.2)**2)
                strip.extend([[x,y-.013,z],[x,y+.013,z],[x,y+.014,z-.004]])
                if i:
                    for k in (3*i,3*i+1):
                        faces.extend([[k-3,k,k+1][::side],[k-3,k+1,k-2][::side]])
            emit(strip,faces,'4b392f' if hero else vest,trunk)
        for x in [-.013,.002,.016]:
            loft([(1.055,.002,.002,x,.157),(1.089,.002,.002,x,.157)],'b18b54',trunk,5)
        for y in (1.055,1.089):
            emit([[-.014,y-.002,.157],[.017,y-.002,.157],[.017,y+.002,.157],[-.014,y+.002,.157]],
                 [[0,1,2],[0,2,3]],'ae8654',trunk)
        # Welt pockets follow the ellipse of the vest at the waist.
        for side in (-1,1):
            edge=[];faces=[]
            for i in range(7):
                x=side*(.055+i*.016)
                z=-.151*sqrt(1-(x/.195)**2)
                y=1.079+i*.0024
                edge.extend([[x,y,z],[x,y+.009,z-.002],[x,y+.014,z+.002]])
                if i:
                    for j in [0,1]:
                        a=i*3+j
                        faces.extend([[a-3,a+1,a][::side],[a-3,a-2,a+1][::side]])
            emit(edge,faces,'403931',trunk)
        for i in range(5):
            y=1.02+i*.058
            loft([(y-.005,.005,.004,.014,-.149),(y+.005,.005,.004,.014,-.149)],'ab906b',trunk,5,cap=True)
    if woman:
        body([(1.115,.286,.196,.135),(1.275,.29,.195,.27),(1.385,.266,.187,.36),(1.441,.21,.159,.34),
              (1.506,.135,.147,.54),(1.575,.109,.15,.635),(1.635,.104,.142,.65),
              (1.684,.102,.143,.39),(1.709,.094,.127,.0),(1.75,.068,.087,0),(1.765,.012,.016,0)],vest,
              lambda x,y,z:(1,2,(y-1.40)/.16),26,5,True)
    for s in [-1,1]:
        k=3 if s<0 else 7
        foot=11 if s<0 else 12
        def leg(x,y,z):
            if y>.7:return k,0,(y-.82)/.13
            return k,k+1,(.538-y)/.16
        def sleeve(x,y,z):
            if y>1.27:return k+2,1,(y-1.364)/.072
            return k+2,k+3,(1.162-y)/.146
        loft([(y,w,d,x*s,z) for y,w,d,x,z in [
            (.084,.064,.073,.114,0),(.096,.065,.074,.114,0),(.119,.065,.076,.114,0),(.128,.079,.091,.114,.005),(.151,.086,.104,.113,.01),(.175,.081,.102,.113,.009),
            (.203,.08,.09,.114,.002),(.251,.084,.091,.113,0),(.331,.094,.103,.112,0),(.404,.1,.111,.108,-.004),
            (.441,.103,.117,.107,-.006),(.482,.102,.117,.105,-.01),(.527,.107,.118,.105,0),(.611,.108,.127,.103,0),
            (.731,.108,.131,.098,0),(.846,.096,.122,.092,0),(.934,.09,.118,.087,0)]],cloth,leg,16,1)
        loft([(y,w*.83,d*.82,x*s,z) for y,w,d,x,z in [
            (.786,.044,.047,.279,-.052),(.795,.05,.05,.279,-.05),(.857,.05,.053,.277,-.038),(.864,.057,.059,.277,-.037),
            (.907,.062,.07,.274,-.023),(.963,.06,.066,.271,-.01),(1.014,.067,.073,.265,.004),(1.055,.064,.072,.259,.009),
            (1.093,.07,.079,.253,.014),(1.132,.069,.077,.246,.012),(1.178,.071,.081,.237,.008),(1.244,.071,.082,.223,.003),
            (1.321,.078,.094,.2,0),(1.363,.075,.088,.19,0),(1.387,.064,.078,.181,0),(1.398,.055,.071,.172,0),(1.41,.049,.064,.158,0),
            (1.42,.024,.034,.139,0)]],cloth,sleeve,14,2,cap=True)
        loft([(y,w,d,.114*s,z) for y,w,d,z in [(0,.053,.131,-.057),(.015,.06,.151,-.067),(.022,.058,.147,-.066),(.031,.059,.148,-.065),(.052,.058,.139,-.058),(.075,.052,.088,-.016),(.114,.05,.064,.004)]],lambda x,y,z:'292521' if y<.022 else '49382d',foot,12,cap=True)
        # Rounded leather welt, separate outsole and stitched vamp.
        loft([(y,w,d,.114*s,z) for y,w,d,z in [
            (.012,.060,.15,-.067),(.017,.062,.153,-.067),(.023,.060,.15,-.067)]],'201c19',foot,24)
        for j in range(4):
            z=-.132+j*.013
            y=.069+j*.005
            strip=[];faces=[]
            for a in range(9):
                x=(a-4)*.009
                h=y-.012*(x/.039)**2
                strip.extend([[.114*s+x,h,z+.005*x/.039],[.114*s+x,h+.001,z+.004+.005*x/.039]])
                if a:
                    idx=2*a
                    faces.extend([[idx-2,idx,idx+1],[idx-2,idx+1,idx-1]])
            emit(strip,faces,'231c19',foot)
        # Toe cap seam and leather heel counter.
        loft([(y,w,d,.114*s,z) for y,w,d,z in [
            (.025,.061,.058,.026),(.045,.059,.056,.027),(.085,.054,.044,.03),(.092,.052,.042,.03)]],
            '3c3029',foot,18)
        v,f=simplify(V,hand,1140)
        v=(v-[4.14,2.55,1.74])@np.array([[.082,-.037,.037],[.043,.064,-.054],[.001,-.068,-.065]])
        # Bring the thumb in and flex progressively from the index to
        # the little finger. Keep the wrist itself at the rig pivot.
        curl=np.clip((-v[:,1]-.095)/.091,0,1)
        outer=np.tanh(v[:,2]*47)
        thumb=np.clip((-v[:,2]-.029)/.021,0,1)*np.clip((-v[:,0]-.015)/.013,0,1)
        v[:,0]-=(.055+.007*outer)*curl**1.44
        v[:,1]+=(.029+.008*outer)*curl**2.6-.009*thumb
        v[:,2]-=(v[:,2]-.006)*.22*np.minimum(1,curl*2)-.014*thumb
        v[:,0]=(v[:,0]+.28)*s
        v[:,1]+=.836
        v[:,2]-=.051
        emit(v,f if s<0 else f[:,::-1],skin,k+3,np.tile([-2.,0.],(len(v),1)))
    p=np.array(P);t=np.array(T)
    # Give each garment its own simplification boundary. A nearest point on
    # the *other* side of a seam would pull vest colours onto the shirt.
    build=[1.,.965,1.10,.96,1.055,1.,.915,.855,1.05][style]
    core=np.clip((1.495-p[:,1])*16,0,1)
    if not woman and style not in (3,7):
        # Keep the crown under the asymmetric wool cap.
        scalp=(p[:,9]>1.5)&(p[:,9]<3.5)&(p[:,1]>1.663)
        inset=np.clip((p[scalp,1]-1.663)/.045,0,1)
        p[scalp,1]-=.032*inset
        p[scalp,0]*=1-.12*inset
        p[scalp,2]*=1-.10*inset
    p[:,0]*=1+(build-1)*core
    p[:,2]*=1+(build-1)*core*.78
    # Relax the neck into the shoulders. Keep hats and lash strips attached.
    p[:,1]-=.018*np.clip((p[:,1]-1.445)/.064,0,1)
    if style==7:
        # A child's cranium is larger relative to their shoulders and legs.
        m=p[:,1]>1.47
        p[m,1]=1.47+(p[m,1]-1.47)*1.066
        p[m,2]*=1.07
    for lod in range(1 if hero else 3):
        target=[19800,4950,1140][lod]
        if len(t)<=target:
            pp,tt=p,t
        else:
            points=[];tris=[];offset=0
            ratio=(target-60)/len(t)
            for start,end,a,b in pieces:
                chunk=p[start:end]
                ids=t[a:b]-start
                count=int(len(ids)*ratio)
                if count<4: continue
                v,f=simplify(chunk[:,:3],ids,count)
                if not len(f): continue
                q=chunk[cKDTree(chunk[:,:3]).query(v)[1]].copy()
                q[:,:3]=v
                points.append(q);tris.append(f+offset)
                offset+=len(v)
            pp=np.vstack(points);tt=np.vstack(tris)
        print(style,lod,len(tt))
        assert len(tt)<=target
        with open('build/person%d%d.bin'%(style,lod),'wb') as file:
            file.write(struct.pack('<ii',len(pp),tt.size))
            file.write(pp.astype('<f4').tobytes())
            file.write(tt[:,::-1].astype('<i4').tobytes())
