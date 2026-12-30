# Single outboard face. model.gd turns the left wheels around before applying spin.
def wheel():
    n=24
    def point(x,r,t):
        return (x,r*cos(t),r*sin(t))
    def lathe(c,section,steps=n):
        loft(c,[[point(x,r,i*tau/steps) for i in range(steps)] for x,r in section],False)
    lathe("292827",[(-.097,.206),(-.127,.301),(-.103,.36)])
    plate("202124",[point(-.097,.206,i*tau/n) for i in range(n)])
    lathe("242324",[(-.103,.36),(0,.373),(.103,.36)])
    lathe("292827",[(.103,.36),(.135,.324),(.145,.281),(.133,.245),(.12,.211)])
    # Bead, turned lip and deep pressed-steel dish.
    lathe(RIM_COLOR,[(.12,.214),(.132,.21),(.129,.198),(.052,.184),(.042,.158)])
    lathe(RIM_COLOR,[(.072,.111),(.099,.094),(.1,.047)])
    for i in range(8):
        # Actual openings: the outer band kicks down into a dark stamped return.
        t=i*tau/8
        rows=[[point(x,r,t+dt*tau/n) for dt in (0,1,2,3)]
              for x,r in [(.042,.158),(.072,.111)]]
        for k in [0,2]:
            plate(RIM_COLOR,[rows[0][k],rows[0][k+1],rows[1][k+1],rows[1][k]])
        edge=[rows[0][1],rows[0][2],rows[1][2],rows[1][1]]
        inner=[(x-.036,y,z) for x,y,z in edge]
        loft("343333",[edge,inner],False)
        plate("111214",inner)
    lathe(K,[(.091,.057),(.118,.053),(.122,.042)],12)
    lathe(W,[(.122,.042),(.125,.036)],12)
    plate("524d46",[point(.125,.036,i*tau/12) for i in range(12)])
    for i in range(6):
        y,z=.078*cos(i*tau/6),.078*sin(i*tau/6)
        rings=[[(x,y+rr*cos(j*tau/6),z+rr*sin(j*tau/6)) for j in range(6)]
               for x,rr in [(.099,.014),(.116,.011)]]
        loft(W,rings,False)
        plate("92897b",rings[-1])
    for i in range(n):
        # Staggered chevrons wrap onto the sidewall. The underside is buried.
        for side in [-1,1]:
            t=(i+side*.16)*tau/n
            pairs=[]
            for x,r,shift,half in [(-.006,.39,.05,.073),(.094,.386,0,.092),
                                    (.137,.307,-.028,.063)]:
                pairs.append([point(x*side,r,t+shift+d*half) for d in [-1,1]])
            panel("33302b",pairs)
            for k in [0,1]:
                foot=point(.069*side,.344,t+(-.094 if k==0 else .094))
                plate("33302b",[pairs[0][k],pairs[1][k],pairs[2][k],foot])
def mount_spare(x,y,z):
    first=len(verts)
    wheel()
    for i in range(first,len(verts)):
        a,b,c=verts[i]
        verts[i]=(x+b,-z-a,y+c)

def chassis(w,a,l):
    box(D,0,.58,0,1.04,.18,2*l-.54)
    for side in (-1,1):
        x=side*.465
        box(K,x,.469,0,.101,.147,2*l-.19)
        for z in [-a,a]:
            if side==1:
                tube("39383a",(-w,.371,z),(w,.371,z),.06,10)
                ball("343333",.08,.354,z,.173,.151,.146)
                tube(K,(.08,.354,z-.106),(.08,.354,z-.146),.116,12,.088)
            # Graduated curved leaves clamped to each axle and hung off the rails.
            for i in range(3):
                length=.426-.073*i
                section=[]
                for offset in [-length,0,length]:
                    y=.293+.83*offset**2-.015*i
                    section.append([(x+u,y+v,z+offset) for u,v in
                                    [(-.043,0),(.043,0),(.043,.013),(-.043,.013)]])
                loft("45413c",section)
            box(W,x,.331,z,.109,.147,.062)
            tube(W,(x*1.35,.376,z),(x,.722,z-.21),.024)
            box("282628",side*w,.35,z+.486,.272,.338,.025,0,-.16)
    tube(K,(.08,.39,-a),(.08,.39,a),.041)
    # Rolled exhaust mouth, blackened inside with a recessed end.
    loft(W,[[(.442+r*cos(i*tau/14),.335+r*sin(i*tau/14),l+z)
             for i in range(14)] for r,z in [(.048,-.646),(.048,.015),(.042,.017)]],False)
    loft("151515",[[(.442+.042*cos(i*tau/14),.335+.042*sin(i*tau/14),l+z)
                     for i in range(14)] for z in [.017,-.134]],False)
    tube("111112",(.442,.335,l-.141),(.442,.335,l-.134),.042,12)
wheel()
save("tyre",530)
