# Single outboard face. model.gd turns the left wheels around before applying spin.
def wheel():
    n=24
    def point(x,r,t):
        return (x,r*cos(t),r*sin(t))
    def lathe(c,section,steps=n):
        loft(c,[[point(x,r,i*tau/steps) for i in range(steps)] for x,r in section],False)
    lathe("292827",[(-.097,.206),(-.127,.301),(-.103,.36)])
    plate("202124",[point(-.097,.206,i*tau/n) for i in range(n)])
    lathe("242324",[(-.103,.36),(0,.367),(.103,.36)])
    lathe("292827",[(.103,.36),(.136,.324),(.144,.305),(.147,.276),
                    (.134,.243),(.135,.226),(.12,.211)])
    # Recessed braking surface visible between the stamped spokes.
    lathe("706861",[(-.028,.091),(-.028,.165),(-.044,.165)],16)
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
        inner=[(x-.026,y*.97,z*.97) for x,y,z in edge]
        loft("343333",[edge,inner],False)
    lathe(K,[(.091,.057),(.118,.053),(.122,.042)],12)
    lathe(W,[(.122,.042),(.125,.036)],12)
    plate("524d46",[point(.125,.036,i*tau/12) for i in range(12)])
    for i in range(6):
        y,z=.078*cos(i*tau/6),.078*sin(i*tau/6)
        rings=[[(x,y+rr*cos(j*tau/6),z+rr*sin(j*tau/6)) for j in range(6)]
               for x,rr in [(.099,.014),(.116,.014),(.12,.01)]]
        loft(W,rings,False)
        plate("92897b",rings[-1])
    blocks=22
    for i in range(blocks):
        # Staggered chevrons wrap onto the sidewall. The underside is buried.
        for side in [-1,1]:
            t=(i+side*.19)*tau/blocks
            pairs=[]
            for x,r,shift,half in [(.003,.356,.064,.078),(.003,.39,.064,.074),
                                   (.096,.387,0,.094),(.127,.361,-.023,.087),
                                   (.14 if side>0 else .119,.3+.012*(i%2),-.031,.056)]:
                pairs.append([point(x*side,r,t+shift+d*half) for d in [-1,1]])
            panel("33302b",pairs)
            for k in [0,1]:
                plate("33302b",[row[k] for row in pairs])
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
            # Flared rubber with a turned lower edge and steel mounting strip.
            offset=.533 if a>1.4 else .493
            loft("282628",[[(side*w+u,y,z+offset+dz+v) for u,v in
                            [(-half,-.01),(-half,.01),(half,.01),(half,-.01)]]
                            for y,dz,half in [(.188,.049,.124),(.209,.037,.142),(.35,.009,.147),(.54,0,.146)]])
            box("656059",side*w,.459,z+offset+.015,.295,.032,.012)
            for dx in [-.11,.11]:
                tube(W,(side*w+dx,.459,z+offset+.017),(side*w+dx,.459,z+offset+.027),.009,5)
    tube(K,(.08,.39,-a),(.08,.39,a),.041)
    # Rolled exhaust mouth, blackened inside with a recessed end.
    loft(W,[[(.442+r*cos(i*tau/14),.335+r*sin(i*tau/14),l+z)
             for i in range(14)] for r,z in [(.048,-.646),(.048,.015),(.042,.017)]],False)
    loft("151515",[[(.442+.042*cos(i*tau/14),.335+.042*sin(i*tau/14),l+z)
                     for i in range(14)] for z in [.017,-.134]],False)
    tube("111112",(.442,.335,l-.141),(.442,.335,l-.134),.042,12)
wheel()
save("tyre",530)
