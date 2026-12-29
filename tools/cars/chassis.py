# Sections run across the tyre. Closed rings keep the sidewalls smooth.
def wheel(spare=False):
    n=26 if spare else 28
    def lathe(c,section):
        loft(c,[[(x,r*cos(t*tau/n),r*sin(t*tau/n)) for t in range(n)] for x,r in section],False)
    lathe("242324",[(-.103,.36),(-.078,.373),(.078,.373),(.103,.36)])
    for side in (-1,1):
        if spare and side>0:continue
        def ring_part(c,section):lathe(c,[(side*x,r) for x,r in section])
        ring_part("292827",[(.103,.36),(.127,.333),(.14,.285),(.131,.239),(.117,.213)])
        ring_part("393735",[(.137,.306),(.141,.298),(.139,.292)])
        ring_part("898782",[(.119,.216),(.128,.213),(.129,.199),(.111,.195),(.072,.179),(.068,.157),(.106,.108),(.112,.061)])
        for i in range(8):
            t=tau*i/8
            y,z=cos(t)*.143,sin(t)*.143
            tube("19191b",(side*.082,y,z),(side*.088,y,z),.026,6)
        tube(K,(.04*side,0,0),(.141*side,0,0),.067,12)
        tube(S,(.141*side,0,0),(.148*side,0,0),.046,10)
        for i in range(5):
            t=tau*i/5
            y,z=cos(t)*.084,sin(t)*.084
            tube(W,(.108*side,y,z),(.127*side,y,z),.011,6)
        for i in range(n):
            t=tau*(i+side*.16)/n
            box("33302b",side*.089,.366*cos(t),.366*sin(t),.089,.035,.047,0,t)
            if not spare and side==1:
                box("2f2c29",0,.376*cos(t+.037),.376*sin(t+.037),.124,.023,.051,0,t+.037)
    if spare:
        lathe("2e2b28",[(.11,.353),(.13,.308),(.13,0)])
        for i in range(n):
            t=i*tau/n
            box("332f29",.041,.37*cos(t),.37*sin(t),.174,.032,.049,0,t)
def mount_spare(x,y,z):
    first=len(verts)
    wheel(True)
    for i in range(first,len(verts)):
        a,b,c=verts[i]
        verts[i]=(x-b,-z+a,y+c)
def chassis(w,a,l):
    box(D,0,.58,0,1.04,.18,2*l-.54)
    for side in (-1,1):
        x=side*.465
        box(K,x,.469,0,.101,.147,2*l-.19)
        for z in [-a,a]:
            if side==1:
                tube("39383a",(-w,.399,z),(w,.399,z),.068,10)
                ball("343333",.08,.386,z,.172,.141,.141)
            for j in range(4):
                cyl("91673d",x*1.16,.469+.051*j,z,.077,.026,8)
            tube(W,(x*1.35,.376,z),(x,.722,z-.21),.024)
            box("282628",side*w,.35,z+.486,.272,.338,.025,0,-.16)
    tube(K,(.08,.39,-a),(.08,.39,a),.041)
    tube(W,(.442,.335,l-.646),(.442,.335,l+.01),.048,12)
    tube("141415",(.442,.335,l),(.442,.335,l+.015),.039,12)
wheel()
save("tyre",530)
