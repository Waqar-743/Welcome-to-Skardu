"""Body sections in Godot axes, dimensions measured from the tyre contact plane."""
def crown(c,z0,z1,w0,w1,y0,y1,depth=.126,bulge=.061):
    # Rolled edges, changing width and convex front and side elevations.
    sections=[]
    for t,h,trim in [(0,-.047,.06),(.013,-.02,.032),(.035,-.005,.012),(.082,0,0),(.4,.021,0),(.8,.011,0),(.98,0,.009),(1,-.03,.035)]:
        w=w0+(w1-w0)*t-trim
        y=y0+(y1-y0)*t+h
        z=z0+(z1-z0)*t
        sections.append([(x*w,y+u,z) for x,u in [(-1,-depth),(-1,-.042),(-.987,-.011),(-.95,.009),(-.77,bulge*.61),(-.42,bulge*.91),(0,bulge),(.42,bulge*.91),(.77,bulge*.61),(.95,.009),(.987,-.011),(1,-.042),(1,-depth)]])
    loft(c,sections)

def arch(side,z):
    # Dark return under the lip runs back to the wheel well liner.
    sections=[]
    lining=[]
    for i in range(19):
        t=(i-9)*pi/18
        def arc(x,r):return (side*(w+x),.39+r*cos(t),z+r*sin(t))
        sections.append([arc(x,r) for x,r in [(-.12,.479),(.138,.479),(.171,.489),(.18,.511),(.164,.544),(.128,.565),(.028,.589),(.018,.52)]])
        lining.append([arc(-.29,.474),arc(.146,.474)])
    loft(K if jeep or small else P,sections)
    panel("17181a",lining)
    plate("19191b",[row[0] for row in lining])
    if not jeep:
        # Accent the arch return so the wheel opening reads even in shade.
        line("413f3b",[row[2] for row in sections],.010,4)
    if jeep or small:
        for i in (3,6,9,12,15):
            x,y,b=sections[i][3]
            tube(W,(x,y,b),(x+side*.006,y,b),.009,6)

def flank(side):
    # Stations sampled around both wheel openings, with a rolled top shoulder.
    stations=[-l+.115,-l+.175,-l+.228]
    for z in [-a,a]:
        stations.extend(z+.505*sin(t*pi/16) for t in range(-8,9))
    stations.extend([-.62,-.5,-.395,.16,.29,.48,.59,l-.20,l-.108,l-.069])
    if pick:stations.extend([.871,.908,.962,.99])
    sections=[]
    for z in sorted(set(stations)):
        dist=abs(abs(z)-a)
        base=max(.495,.39+sqrt(max(0,.505**2-dist**2)))
        shoulder=1.207
        if jeep:
            if z<-.77:
                shoulder=.995
                # The leading edge of the flat wing is exposed over the tyre.
                base=max(base,min(.948,.54+(-z-.707)*.48))
                if z<-a:base=max(base,.88)
            elif -.49<z<.29: shoulder=.957
            elif z<.49 and z>=.29: shoulder=1.042
        elif small and z<front:shoulder-=((z-front)/(l+front))**2*.105
        elif not small and z<front:shoulder+=.023*min(1.,front-z)
        if pick and z>=.962:shoulder=1.256
        x=w+.084-max(0,abs(z)-l+.232)**2*4.3
        h=shoulder-base
        profile=[(x-.127,base),(x-.042,base),(x-.01,base+h*.14),(x,base+h*.47),(x-.008,base+h*.75),(x-.018,base+h*.91),(x-.045,shoulder-.012),(x-.094,shoulder),(w-.102,shoulder-.018),(w-.12,base+.028)]
        if pick and z==.962:
            loft(P,sections)
            sections=[]
        sections.append([(side*u,y,z) for u,y in profile])
    loft(P,sections)
    x=side*(w+.09)
    for z in [-a,a]:arch(side,z)
    # Step rail and a turned-down anti-slip top.
    tube(K,(x,.46,-a+.51),(x,.46,a-.51),.046,10)
    box(W,x,.495,0,.15,.02,2*a-1.08)
    for i in range(3):box(D,x+side*.035*i,.508,0,.012,.011,2*a-1.09)
    for z in ([-.5,.43] if jeep or small else [-.76,.295,.863 if pick else 1.147]):
        z2=z if z<.6 or pick else a-.54
        line(D,[(x-side*.022,.548,z2),(x,.68,z2),(x,.93,z),(x-side*.026,1.17 if not jeep else 1.04,z)],.007)
        if z>0:
            y=.876 if jeep else 1.087
            box(D,x,y,z-.135,.027,.064,.165,.01)
            box(S if not small else K,x+side*.024,y+.008,z-.135,.03,.025,.147,.009)
        if z<0 and (jeep or small):
            for y in [.629,.895]:
                box(P,x+side*.012,y,z,.03,.057,.124,.01)
                cyl(W,x+side*.033,y,z,.013,.078)
                for d in [-1,1]:tube(S,(x,y,z+d*.041),(x+side*.035,y,z+d*.041),.008,6)
    # Door decal sits below the open jeep's shoulder.
    size=.348 if jeep else .437
    decal(j,(x,.743 if jeep else .832,-.115),(0,0,-side*size),size)
    if not jeep:
        for y,c,h in [(.629,"6c655a" if j==1 else P,.078),(.676,D,.012),(.685,W,.006)]:
            box(c,x,y,0,.023,h,2*a-1.13,.005)
    if not jeep:
        box(O,x,1.065,-a,.013,.039,.116,.004)
        # Side crease, upper door gaps and fuel hatch.
        box(K,x-side*.02,1.145,-.055 if pick else .282,.015,.01,1.846 if pick else 2*a-.465)
        if side==1:
            z=a+.193
            line(K,[(x,.994,z),(x,1.113,z),(x,1.113,z+.161),(x,.994,z+.161),(x,.994,z)],.005)
    if pick:
        box(D,x-side*.082,.841,.935,.08,.684,.064)
        box(K,side*.745,1.06,1.696,.056,.387,1.448)
        box(D,side*.802,1.26,1.716,.162,.027,1.51,.011)
    if jeep:
        # Stamped flat wings project well beyond the engine compartment.
        crown_wing=side*(w-.022)
        box(P,crown_wing,1.008,-1.333,.428,.061,1.082,.026)
        tube(K,(side*.959,.981,-1.782),(side*.959,.981,-.829),.013)
        box(K,side*.736,.942,-1.273,.37,.03,.895)
        box(O,crown_wing,1.064,-1.722,.125,.049,.104,.019)
        box(P,side*.553,.808,-1.239,.094,.465,1.23,.022)
        for z in [-1.732,-.831]:
            line(K,[(side*.605,1.023,z),(side*.61,1.137,z)],.015)
            box(S,side*.606,1.13,z,.028,.061,.036)

def light(x,y,z,r):
    # Recess and stepped reflector, fluted glass cover.
    tube(D,(x,y,z+.068),(x,y,z),r*1.19,20)
    tube(S,(x,y,z+.011),(x,y,z-.009),r*1.07,20)
    tube(K,(x,y,z-.009),(x,y,z-.013),r*.97,20)
    tube("d1cbb7",(x,y,z-.012),(x,y,z-.024),r*.901,20,r*.78)
    tube(G,(x,y,z-.021),(x,y,z-.03),r*.944,20,r*.76)
    for k in range(-3,4):
        h=r*sqrt(.63-(k*.206)**2)
        box(L,x+r*k*.206,y,z-.026,.004,h*2,.004)
    ball("f9edcc",x,y,z-.033,.026,.019,.009,8)

def scoop():
    # Arched lip tapering into the bonnet. The mouth returns inside the lip.
    section=[(-1,0),(-.97,.45),(-.87,.83),(-.72,.94),(-.43,.98),(0,1),
             (.43,.98),(.72,.94),(.87,.83),(.97,.45),(1,0)]
    def hoop(z,w,h,base):
        return [(x*w,base+h*y,z) for x,y in section]
    foot=[(-1.91,.277,.009),(-1.883,.304,.019),(-1.81,.32,.021),
          (-1.57,.307,.025),(-1.411,.281,.014),(-1.36,.247,.004)]
    loft("262629",[hoop(z,w,h,1.269) for z,w,h in foot])
    lip=hoop(-1.91,.262,.071,1.283)
    panel(P,[lip,hoop(-1.914,.273,.082,1.281),hoop(-1.893,.289,.099,1.279),
             hoop(-1.827,.305,.108,1.28),hoop(-1.714,.305,.099,1.282),
             hoop(-1.565,.291,.066,1.283),hoop(-1.414,.261,.019,1.276),
             hoop(-1.372,.235,.006,1.273)])
    throat=hoop(-1.846,.253,.064,1.288)
    panel("191c1f",[lip,throat])
    plate("0b0c0d",throat)
    for x in [-.17,0,.17]:
        box("2a2b2c",x,1.317,-1.87,.007,.068,.043)

def nose():
    z=-l+.073
    box(P,0,.844,z+.087,1.17 if jeep else 2*w+.062,.534,.18,.055)
    if not jeep:
        box(P,0,.698,z+.019,2*w+.092,.13,.163,.038)
        for side in [-1,1]:
            box(P,(w-.019)*side,.871,z+.105,.133,.472,.209,.042)
            box(P,side*(w-.01),.646,z+.118,.207,.112,.259,.041)
    if jeep:
        # Rolled metal surround with a narrow, recessed radiator.
        box(D,0,.886,z-.018,.642,.414,.055,.023)
        for i in range(-3,4):box(P,i*.093,.889,z-.055,.046,.436,.045,.017)
        for d in [-1,1]:
            light(d*.444,.984,z-.041,.101)
            light(d*.261,.714,z-.198,.087)
            tube(K,(d*.261,.58,z-.15),(d*.261,.744,z-.15),.031)
            tube(O,(d*.441,.802,z+.013),(d*.441,.802,z-.022),.044,12)
    elif small:
        box(D,0,.952,z-.016,1.376,.305,.074,.02)
        for i in range(-4,5):box(W,i*.09,.945,z-.057,.023,.196,.013)
        for d in [-1,1]:light(d*.535,.944,z-.054,.102)
    elif not pick:
        # Full-width pressed grille with inset lamps and an upper and lower bead.
        box(P,0,.921,z+.061,1.744,.578,.178,.038)
        box(D,0,.949,z-.038,1.727,.399,.068,.022)
        for y in [.76,1.138]:box(S,0,y,z-.082,1.694,.021,.025)
        for i in range(6):box("74716a",0,.816+i*.053,z-.078,.993,.018,.031)
        for side in [-1,1]:
            light(side*.661,.948,z-.091,.133)
            box(O,side*.825,.946,z-.089,.055,.227,.038,.009)
            box(K,side*.635,.683,z-.037,.346,.086,.063,.018)
            box(L,side*.635,.683,z-.073,.312,.052,.013)
    else:
        box(P,0,.924,z+.047,1.737,.575,.171,.029)
        box(D,0,.962,z-.012,.94,.305,.102,.046)
        for i in range(5):
            box(S,0,.815+i*.058,z-.075,.787+i*.037,.031,.047,.009)
        for side in [-1,1]:
            box(P,side*.687,.942,z+.021,.453,.365,.176,.06)
            box(K,side*.69,.978,z-.057,.451,.208,.061,.025)
            box("75503a",side*.877,.979,z-.044,.07,.185,.133,.026)
            x=side*.663
            box(K,x,.977,z-.011,.439,.227,.112,.044)
            box("c2bdb3",x,.977,z-.07,.39,.175,.033,.014)
            for d in [-1,1]:
                tube("ece5d3",(x+d*.073,.98,z-.071),(x+d*.073,.98,z-.095),.068,12,.043)
            for k in range(10):box(L,x+(k-5)*.03,.98,z-.094,.006,.145,.008)
            box(G,x,.976,z-.098,.376,.16,.009)
            box(O,side*.833,.974,z-.087,.067,.147,.035,.012)
            box(D,x,.804,z-.055,.277,.069,.056,.022)
            tube(K,(side*.452,.49,z-.18),(side*.499,1.,z-.20),.038)
            light(side*.684,.549,z-.179,.063)
        tube(K,(-.49,1.,z-.20),(.49,1.,z-.20),.044,10)
        scoop()
    box(W,0,.397,z+.087,1.,.192,.088,0,-.43)
    for i in range(5):box(D,(i-2)*.135,.381,z+.023,.079,.055,.021)
    for d in [-1,1]:
        zb=d*(l-.036)
        box(S if pick and d==1 else K,0,.54,zb,2*w+.244,.176,.214,.044)
        box(D,0,.535,zb+d*.11,.49,.145,.027,.009)
        decal(j,(0,.537,zb+d*.129),(.46*d,0,0),.119,True)
        for side in [-1,1]:
            box(D,side*(w+.033),.543,zb-d*.074,.214,.184,.306,.044)
            if not jeep:
                box(K,side*(w+.024),.553,zb-d*.158,.225,.201,.44,.053)
                box("433e38",side*.481,.552,zb+d*.11,.273,.068,.022,.008)
            if jeep:
                x=side*.56
                line("b54529",[(x-.039,.535,zb+d*.1),(x-.027,.461,zb+d*.143),(x+.027,.461,zb+d*.143),(x+.039,.535,zb+d*.1)],.017,8)


def greenhouse():
    tw=w-(.046 if jeep else .106)
    bw=w+.012
    low=1.203
    high=height-.052
    screen=[(-bw,low,front),(bw,low,front),(tw,high,top),(-tw,high,top)]
    plate(G,screen)
    line(D,screen+[screen[0]],.021,8)
    for y,z,u in [(low,front,bw),(high,top,tw)]:
        box(P,0,y+(.031 if y==high else -.031),z,2*u+.082,.062,.075,.019)
    for side in (-1,1):
        x=side*bw
        tx=side*tw
        tube(P,(x,1.166,front),(tx,height,top),.043,10)
        tube(D,(x,1.21,front+.107),(x*1.253,1.354,front+.09),.022)
        box(D,x*1.25,1.382,front+.079,.189,.149,.084,.03)
        box("929fa4",x*1.25,1.382,front+.126,.158,.119,.012,.005)
        box(D,side*.391,1.195,.557,.478,.601,.183,.061,.148)
        box("484440",side*.391,1.201,.452,.324,.445,.06,.018,.148)
        box(K,side*.391,1.584,.615,.28,.211,.149,.055)
        for z in [front-.166,front-.249]:
            box(W,side*.364,1.289,z,.064,.016,.084,.005)
        tube(K,(side*.323,1.307,front-.206),(side*.404,1.307,front-.206),.012)
        if jeep:
            tube(K,(x,1.073,.638),(tx,height,.604),.047,10)
            tube(K,(tx,height,.604),(x,1.156,l-.228),.044,10)
            tube(K,(tx,height,.604),(tx,height,top),.038)
            tube("423833",(tx,high,.55),(tx,high,top+.054),.05)
            tube(K,(side*.719,1.16,front+.093),(side*.675,high,top+.093),.041)
            for y in [1.268,1.671]:
                cyl("a17649",side*.697,y,front+.126,.048,.025)
            box(S,x,1.174,front,.079,.113,.095,.013)
        else:
            # Each door light has its own sloping sides and inset rubber gasket.
            splits=[(front,top),(.325,.325)]
            if j==1:splits.append((1.224,1.21))
            splits.append((end,end-(.043 if pick else .103)))
            for i,(bottom,upper) in enumerate(splits[1:]):
                b,t=splits[i]
                pts=[(x,low,b+.036),(x,low,bottom-.036),(tx,high,upper-.037),(tx,high,t+.037)]
                plate(G,pts)
                line(D,pts+[pts[0]],.021)
                tube(P,(x,low-.046,bottom),(tx,height,upper),.06 if i==len(splits)-2 else .048,8)
                tube(D,(x+side*.033,low,bottom),(tx+side*.033,high,upper),.026)
                # Radiused gasket corners and rain gutter.
                for sign,lo,hi in [(1,b,t),(-1,bottom,upper)]:
                    tube(D,(x,low+.059,lo+.038*sign),(x,low+.007,lo+.095*sign),.019)
                    tube(D,(tx,high-.059,hi+.038*sign),(tx,high-.007,hi+.095*sign),.019)
            tube(K,(tx+side*.068,high+.053,top),(tx+side*.068,high+.053,end-.079),.012)
            if pick:
                tube(S,(x,1.209,1.063),(x,1.806,1.063),.043)
                tube(S,(x,1.778,1.063),(x,1.255,1.694),.043)
            if small:
                tube(P,(x,low,.456),(tx,high,.456),.118,10)
                tube(P,(x,low,end-.116),(tx,high,end-.209),.119,10)
                for y in [1.1,1.134,1.168]:box(D,x+side*.082,y,-.643,.011,.012,.119)
            if j==1:
                tube(P,(x,low,end-.071),(tx,high,end-.173),.107,10)
                tube(D,(tx,height+.134,-.05),(tx,height+.134,1.994),.028)
                for z in [.045,1.902]:box(K,tx,height+.083,z,.061,.113,.16,.019)
    if jeep:
        tube(K,(-tw,height,.604),(tw,height,.604),.045)
        tube(K,(-bw,1.14,.653),(tw,height,.653),.032)
        tube(D,(-.848,.982,-.859),(-.848,1.939,-.753),.057)
        box(K,-.848,1.946,-.807,.143,.109,.19,.032)
        for i in range(3):box(D,-.848,1.92+i*.023,-.902,.111,.009,.016)
    else:
        back=end-(.043 if pick else .103)
        pts=[(-bw,low,end),(bw,low,end),(tw,high,back),(-tw,high,back)]
        plate(G,pts)
        line(D,pts+[pts[0]],.029)
        crown(P,top-.047,back+.061,tw+.078,tw+.079,height,height,.073,.044)
        box(P,0,1.184,end,2*bw,.094,.13,.031)
        if pick:
            tube(S,(-bw,1.806,1.063),(bw,1.806,1.063),.044)
            box(P,0,.881,.843,2*w,.647,.11,.025)
            box(K,0,1.055,1.005,1.51,.387,.063)
            box(D,0,1.054,2.407,1.478,.391,.064)
            box(P,0,1.224,2.462,1.69,.106,.147,.019)
            box(K,0,.866,1.729,2*w,.083,1.486)
            for i in range(-5,6):box(D,.122*i,.914,1.714,.039,.025,1.357)
        else:
            tube(K,(0,1.264,end+.038),(.456,1.297,end+.038),.012)
            box(D,.444,1.308,end+.04,.548,.021,.014)
            for side in [-1,1]:
                box(K,side*.393,1.271,1.292,.529,.451,.177,.05)
                box(D,side*.393,1.544,1.292,.267,.214,.143,.05)

def rear():
    z=l-.078
    box(P,0,.887,z-.084,w*2+.089,.611,.196,.052)
    box(K,0,1.028,z+.016,.262,.072,.035,.012)
    box(W,0,1.052,z+.041,.215,.023,.032,.008)
    for side in [-1,1]:
        x=side*(w-.056)
        if small:
            box(D,side*.53,.535,l+.086,.367,.126,.04,.013)
            for k,c in enumerate([L,"f60907",O]):box(c,side*(.421+k*.109),.536,l+.11,.1,.098,.013,.004)
        else:
            box(D,x,.916,z+.024,.191,.385,.091,.035)
            for i,c in enumerate(["f60907",L,"f60907",O]):
                box(c,x,.784+i*.087,z+.066,.166,.081,.057,.017)
            for d in [-1,1]:
                box("761c14",x+d*.058,.91,z+.097,.006,.322,.006)
        line(K,[(side*(w-.168),.624,z+.018),(side*(w-.155),1.178,z+.018)],.007)
        for y in [.678,1.125]:box(W,side*(w-.167),y,z+.028,.092,.031,.022)
    if small or jeep:
        box(D,.114,.956,z+.08,.257,.261,.204,.031)
        mount_spare(.139,1.062,l+.127)
        if jeep:
            box("676a4a",-.458,1.102,l+.029,.306,.482,.161,.032)
            for d in [-1,1]:
                tube("363828",(-.458+d*.11,1.274,l+.114),(-.458-d*.11,.927,l+.114),.016)
                box(K,-.458+d*.103,1.102,l+.127,.024,.506,.021)
            box("50543c",-.458,1.367,l+.022,.23,.049,.082,.013)
    elif pick:
        box(P,0,.917,z+.035,1.273,.545,.057,.018)
        box(D,0,1.065,z+.074,.292,.091,.029,.012)
        box(W,0,1.081,z+.094,.224,.035,.018)
        for side in [-1,1]:
            box(D,side*.646,.923,z+.041,.024,.571,.052)
            box(W,side*.474,.657,z+.077,.132,.041,.034)
        for y in [.752,.975]:box(P,0,y,z+.068,1.147,.028,.022,.01)
    else:
        box(D,0,.901,z+.015,1.296,.014,.021)

for j,(name,P,w,a,l) in enumerate([("jeep","b48347",.78,1.18,1.913),("wagon","ded5bd",.82,1.43,2.39),("pickup","496878",.81,1.54,2.58),("compact","7a8966",.69,1.08,1.731)]):
    jeep,pick,small=j==0,j==2,j==3
    end=.853 if pick else l-.113
    front=-.65 if jeep else -.855
    top=front+(.09 if jeep else (.224 if pick else (.178 if j==1 else .351)))
    height=[1.854,1.952,1.896,1.928][j]
    chassis(w,a,l)
    for side in [-1,1]:flank(side)
    box(K,0,.721,0,2*w-.18,.13,1.3,.042)
    box("574e44",0,1.158,front+.117,2*w-.079,.173,.251,.043)
    box(K,0,.892,0,.17,.238,1.13,.028)
    box("34312d",0,.803,.541 if pick else .864,1.262,.161,.591)
    box(P,0,.861,(-l+front+.1)*.5,1.151 if jeep else 2*w-.272,.563,l+front-.123,.059)
    crown(P,-l+.039,front+.015,.568 if jeep else w+.042,.643 if jeep else w+.026,1.134 if jeep else (1.114 if small else 1.231),1.211,bulge=.125 if small else (.061 if jeep else .033))
    for side in [-1,1]:
        tube(K,(side*(.565 if jeep else w-.155),1.138 if jeep or small else 1.25,-l+.121),(side*(.628 if jeep else w-.145),1.221,front-.041),.007)
    nose()
    greenhouse()
    rear()
    save(name,2740)
