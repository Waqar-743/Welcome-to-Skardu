"""Driver's station. UV.x outside the atlas tags animated groups."""
def mark(first,group):
    for i in range(first,len(verts)):uv[i]=(group,.82)

def dash_ring(x,y,z,radius,section,n=32):
    loft("292726", [[(x+(radius+offset)*cos(a*tau/n),y+(radius+offset)*sin(a*tau/n),z+depth)
        for offset,depth in section] for a in range(n+1)],False)

def switches(jeep):
    for i in range(4):
        x=-.098+i*.061
        sticker((x,1.157,-.305),(.058,0,0),(0,.019,0),(256*i+1,329,256*i+254,380))
        if jeep:
            tube(D,(x,1.108,-.34),(x,1.108,-.312),.019,12)
            tube(S,(x,1.108,-.311),(x,1.091,-.283),.006)
            ball("aa502c" if i==2 else K,x,1.091,-.282,.01,.01,.014,8)
        else:
            box(D,x,1.111,-.326,.048,.057,.033,.006)
            box("534f49",x,1.111,-.309,.034,.045,.016,.004,.18)
            box(O if i==2 else W,x,1.125,-.298,.02,.004,.003)

def trip_timer():
    box(D,-.196,1.261,-.375,.264,.116,.124,.017)
    box("a2b19a",-.217,1.273,-.31,.187,.057,.009)
    # Reset stopwatch with two pairs of seven-segment zeroes.
    for x in [-.282,-.245,-.189,-.152]:
        for sign in [-1,1]:
            box("202321",x+sign*.012,1.273,-.304,.004,.04,.002)
            box("202321",x,1.273+sign*.019,-.304,.021,.004,.002)
    for y in [1.266,1.28]:
        box(D,-.217,y,-.304,.005,.005,.002)
    for i,c in enumerate([S,"c84828"]):
        tube(c,(-.095,1.244+i*.039,-.314),(-.095,1.244+i*.039,-.299),.012,10)
    for i in range(5):
        box(W,-.283+i*.034,1.226,-.31,.022,.01,.011)

def dashboard(kind):
    jeep=kind=="jeep"
    small=kind=="compact"
    face,brow,width={
        "jeep":("b88750","956035",1.44),
        "wagon":("805942","543e33",1.51),
        "pickup":("373a3b","524d45",1.49),
        "compact":("a6a79c","777a76",1.29)
    }[kind]
    box(face,0,1.12,-.461,width,.214 if small else .292,.253,.012 if jeep else .033)
    if jeep:
        box(brow,0,1.253,-.477,width,.037,.286,.009)
        box(brow,-.409,1.119,-.331,.442,.158,.018,.007)
        box(face,-.409,1.119,-.32,.424,.144,.014,.006)
        for x in [-.65,-.164,.135,.65]:
            for y in [1.02,1.219]:
                tube(S,(x,y,-.337),(x,y,-.319),.009,8)
                box(K,x,y,-.318,.012,.002,.002)
        for x in [-.564,-.254]:
            box(K,x,1.043,-.31,.061,.019,.018)
            tube(W,(x-.029,1.043,-.3),(x+.029,1.043,-.3),.007)
        tube(D,(-.409,1.159,-.323),(-.409,1.159,-.297),.019,12)
        tube(S,(-.409,1.159,-.298),(-.409,1.159,-.292),.014)
    elif kind=="wagon":
        box(brow,0,1.245,-.448,width,.098,.345,.042)
        box("3b2d24",-.424,1.142,-.333,.6,.109,.034,.012)
        for i,c in enumerate(["a45f34","b47c47","92532c","a76438","8f4e2a","99542a"]):
            box(c,-.424,1.105+i*.015,-.315,.57,.015,.005)
        for y in [1.096,1.19]:
            box("c0ab85",-.424,y,-.31,.57,.006,.006)
        line("352820",[(-.605,1.13,-.315),(-.565,1.13,-.226),(-.245,1.13,-.226),(-.205,1.13,-.315)],.024,12)
        for x in [-.568,-.252]:
            tube("beaa89",(x,1.13,-.226),(x+.009,1.13,-.226),.026,12)
    elif kind=="pickup":
        box(brow,0,1.241,-.46,width,.083,.316,.025)
        for x in [-.61,-.23,.031]:
            box("1b1b1b",x,1.244,-.454,.177,.052,.29,.011)
            for i in range(5):
                box("605a50",x,1.272,-.564+i*.047,.158,.004,.015)
        box("16191c",-.385,1.112,-.326,.497,.13,.051,.01)
        box("46494a",-.385,1.11,-.298,.323,.105,.009)
        box("101112",-.385,1.135,-.291,.275,.019,.009)
        for x in [-.586,-.184]:
            tube(W,(x,1.112,-.307),(x,1.112,-.296),.034,16)
            tube(K,(x,1.112,-.297),(x,1.112,-.27),.029,16)
            box(S,x,1.129,-.269,.004,.014,.004)
        for i in range(6):
            box("292929",-.503+i*.047,1.091,-.289,.037,.024,.017)
            box(O,-.503+i*.047,1.091,-.279,.015,.004,.003)
    else:
        box(brow,0,1.216,-.462,width,.038,.266,.015)
        box("666660",-.407,1.123,-.331,.379,.125,.021,.007)
        box("bab9ac",-.407,1.123,-.319,.364,.112,.012,.004)
        box(K,-.407,1.146,-.308,.111,.027,.019,.006)
        trip_timer()
    box("302e2b",0,1.129,-.322,.249,.108,.03,.005)
    switches(jeep)
    box("272624",.391,1.176,-.352,.444 if small else .476,.263,.143,.053)
    if not jeep:
        box(brow,.391,1.302,-.348,.44 if small else .474,.029 if small else .052,.146 if small else .208,.017)
    # Map light clipped to the header rail. The jeep has no roof.
    z,y={"jeep":(-.56,1.817),"wagon":(-.677,1.924),"pickup":(-.631,1.864),"compact":(-.504,1.897)}[kind]
    box(K,-.425,y,z+.04,.084,.053,.066,.008)
    line(D,[(-.425,y,z+.04),(-.425,1.774,z+.112),(-.39,1.716,z+.134)],.009,8)
    tube("383a38",(-.391,1.727,z+.133),(-.373,1.688,z+.159),.022,12,.039)
    tube("f4cb85",(-.373,1.688,z+.159),(-.37,1.682,z+.163),.031,12)

def cabin(kind):
    dashboard(kind)
    for j,x in enumerate([.292,.49]):
        tube(D,(x,1.198,-.36),(x,1.198,-.286),.102,32)
        tube(S,(x,1.198,-.287),(x,1.198,-.273),.097,32)
        tube("15191b",(x,1.198,-.274),(x,1.198,-.268),.091,32)
        # Radial mapping keeps corners of the square dial out of the chrome bezel.
        pts=[(x+.089*sin(i*tau/40),1.198+.089*cos(i*tau/40),-.266) for i in range(40)]
        start=len(verts)
        plate("ffffff",pts)
        for i in range(40):
            uv[start+i]=((j*256+128+125*sin(i*tau/40))/1024,(512-125*cos(i*tau/40))/1024)
        first=len(verts)
        tube("ff480a",(x,1.18,-.261),(x,1.277,-.261),.004,6,.0015)
        mark(first,j+3)
        tube(W,(x,1.198,-.266),(x,1.198,-.253),.008,8)
    # Rubber gaiter, gear stick and knob.
    for i in range(5):cyl(K,.061,.931+.014*i,-.122,.061-.007*i,.015)
    first=len(verts)
    tube(W,(.061,.963,-.122),(.061,1.124,-.146),.011)
    ball(D,.061,1.131,-.146,.036,.043,.035)
    cyl(S,.061,1.169,-.146,.019,.006)
    mark(first,5)
    tube(D,(.39,1.024,-.325),(.39,1.08,-.137),.047,14)
    first=len(verts)
    section=[(.021*cos(i*tau/10),.022*sin(i*tau/10)) for i in range(10)]
    dash_ring(.39,1.08,-.112,.18,section,52)
    for i in range(64):
        def stitch(t):return (.39+.163*cos(t),1.08+.163*sin(t),-.098)
        tube("af9568",stitch(i*tau/64),stitch((i+.57)*tau/64),.00135,4)
    for a in [.076,pi-.076,pi*1.5]:
        tube("79746a",(.39,1.08,-.091),(.39+.175*cos(a),1.08+.175*sin(a),-.111),.032,6,.017)
        for radius in [.079,.114]:
            tube(D,(.39+radius*cos(a),1.08+radius*sin(a),-.074),(.39+radius*cos(a),1.08+radius*sin(a),-.066),.009,8)
    tube(K,(.39,1.08,-.146),(.39,1.08,-.068),.062,20)
    tube("161716",(.39,1.08,-.069),(.39,1.08,-.061),.04,20)
    for i in range(6):
        x,y=.39+.05*cos(i*tau/6),1.08+.05*sin(i*tau/6)
        tube(S,(x,y,-.068),(x,y,-.062),.004,6)
    box("e7b856",.39,1.26,-.111,.017,.045,.046,.006)
    mark(first,2)
    first=len(verts)
    for d in [-1,1]:
        x=.39+d*.177
        leather="403d39"
        # Short palm behind the knuckle line. Each finger follows the rim curvature.
        ball(leather,x+d*.004,1.11,-.068,.04,.052,.029,12)
        ball("554f47",x+d*.011,1.112,-.049,.029,.038,.013,8)
        for i in range(4):
            angle=.024+i*.128
            reach=[3.22,3.5,3.63,3.46][i]
            # Roll each cross-section from the back of the hand around the outside.
            rings=[]
            for t,rr in [(-.85,.012),(-.36,.012),(0,.011),(.52,.011),(1.09,.011),
                        (1.61,.011),(2.17,.010),(2.82,.010),(reach-.14,.009),(reach,.005)]:
                rings.append([(.39+d*((.18+(.034+rr*cos(u))*sin(t))*cos(angle)-rr*sin(u)*sin(angle)),
                    1.08+(.18+(.034+rr*cos(u))*sin(t))*sin(angle)+rr*sin(u)*cos(angle),
                    -.112+(.038+rr*cos(u))*cos(t)) for u in [k*tau/8 for k in range(8)]])
            loft(leather,rings)
        tube(leather,(x-d*.008,1.101,-.063),(x-d*.045,1.131,-.086),.022,10,.014)
        tube(leather,(x-d*.045,1.131,-.086),(x-d*.042,1.146,-.111),.014,10,.012)
        ball(leather,x-d*.042,1.146,-.111,.012,.012,.012,8)
        tube(leather,(x,1.096,-.066),(x+d*.026,1.057,-.01),.032,12,.039)
        tube("292827",(x+d*.013,1.076,-.039),(x+d*.026,1.056,-.011),.041,12,.044)
        tube("c45832",(x+d*.022,1.063,-.021),(x+d*.026,1.056,-.011),.044,12,.045)
        # The glove end rotates about the wheel hub. Hold the elbow ring in
        # place inside the upper sleeve, so even crossed hands stay connected.
        loft("48515a",[[(.39+d*dx+rr*cos(i*tau/12),y+rr*sin(i*tau/12),z) for i in range(12)]
            for z,dx,y,rr in [(-.017,.201,1.061,.042),(.008,.204,1.052,.055),
                               (.021,.206,1.048,.052),(.033,.208,1.045,.058),
                               (.065,.212,1.037,.062),(.083,.214,1.03,.067),
                               (.092,.216,1.024,.057),(.104,.218,1.021,.066),
                               (.127,.22,1.016,.069),(.158,.223,1.012,.071),
                               (.19,.225,1.009,.072),(.206,.223,1.008,.07)]])
        # Still steering group 2. V distinguishes hands from the empty showroom wheel.
        for i in range(first,len(verts)):uv[i]=(2,1.23)
        first=len(verts)
    box(D,0,1.705,-.396,.279,.091,.043,.018)
    box(S,0,1.705,-.37,.26,.076,.012,.005)
    first=len(verts)
    box("c3c7c8",0,1.705,-.362,.254,.068,.006)
    mark(first,8)
    tube(D,(0,1.705,-.41),(0,1.823,-.447),.013)
    for i,x in enumerate([-.563,.132]):
        first=len(verts)
        tube(K,(x,1.242,-.613),(x+.064,1.257,-.613),.011,6,.007)
        tube(D,(x+.064,1.257,-.613),(x+.302,1.281,-.613),.006,6)
        box(K,x+.307,1.28,-.608,.041,.021,.019)
        tube(W,(x,1.242,-.631),(x,1.242,-.608),.014,6)
        for d in [-1,1]:
            tube(K,(x+.307,1.28,-.616),(x+.307+d*.129,1.281,-.609),.005,5)
        panel("292827",[[(x+u,y,-.609) for u,y in
                         [(.107,1.286+d),(.307,1.27+d),(.514,1.286+d)]]
                         for d in [-.006,.006]])
        mark(first,6+i)
    save("cabin_"+kind)

for kind in ["jeep","wagon","pickup","compact"]:
    cabin(kind)

# One smooth crown. Closely spaced ring pairs give a painted edge without
# floating stripe geometry. At the chin the lower shell projects forward.
shell,ink,oxide,honey="d2c7ab","263848","b63d24","e8ac54"
profile=[
    # height, radii, centre Z, rake (lower at back), colour
    (1.447,.114,.141,.245,.021,D),
    (1.451,.134,.164,.235,.018,D),
    (1.462,.139,.175,.232,.016,D),
    (1.463,.139,.175,.232,.016,ink),
    (1.49,.147,.191,.229,.008,ink),
    (1.491,.147,.191,.229,.008,honey),
    (1.498,.149,.192,.229,.007,honey),
    (1.499,.149,.192,.229,.007,shell),
    (1.532,.155,.193,.235,.006,shell),
    (1.559,.158,.187,.246,-.007,shell),
    (1.585,.159,.184,.251,-.026,shell),
    (1.586,.159,.184,.251,-.026,ink),
    (1.615,.158,.182,.253,-.033,ink),
    (1.616,.158,.182,.253,-.033,shell),
    (1.623,.157,.18,.254,-.034,shell),
    (1.624,.157,.18,.254,-.034,oxide),
    (1.662,.15,.169,.255,-.029,oxide),
    (1.663,.15,.169,.255,-.029,shell),
    (1.701,.134,.146,.256,-.014,shell),
    (1.729,.106,.112,.258,-.006,shell),
    (1.75,.067,.066,.259,0,shell),
    (1.761,.024,.024,.26,0,shell)]
def helmet_point(row,t,extra=0):
    y,rx,rz,z,slope=row[:5]
    return (.39+(rx+extra)*sin(t),y+slope*cos(t),z-(rz+extra)*cos(t))

n=32
first=len(verts)
loft(shell,[[helmet_point(row,i*tau/n) for i in range(n)] for row in profile])
for i,row in enumerate(profile):
    rgb=[min(.7,(x/255)**2.2) for x in bytes.fromhex(row[-1])]
    for k in range(n):
        colors[first+i*n+k][:3]=rgb

# Smoked shield, lower gasket, rolled peak and ventilated chin.
angles=[i*.11 for i in range(-13,14)]
def shield(c,rows):
    panel(c,[[helmet_point(row,t) for t in angles] for row in rows])
shield("1c2124",[(1.545,.162,.196,.244,-.006),(1.557,.165,.2,.246,-.006)])
shield("273640",[(1.556,.165,.2,.246,-.006),(1.592,.168,.206,.249,0),
                 (1.641,.161,.198,.251,.003)])
shield(ink,[(1.65,.154,.176,.252,0),(1.649,.165,.227,.25,0),
            (1.641,.165,.229,.25,0),(1.638,.158,.193,.25,0)])
panel(ink,[[helmet_point(row,i*.1) for i in range(-4,5)] for row in [
    (1.479,.146,.19,.228,.009),(1.508,.157,.21,.226,.004),(1.542,.163,.195,.237,0)]])
for y in [1.502,1.514,1.526]:
    box("121517",.39,y,.025+abs(y-1.512)*.55,.068,.005,.021)
for d in [-1,1]:
    for x,radius,c in [(.154,.035,D),(.168,.029,"79786d"),(.172,.019,ink),(.175,.007,W)]:
        tube(c,(.39+x*d,1.598,.226),(.39+(x+.005 if x>.154 else .17)*d,1.598,.226),radius,14)
    box(D,.39+d*.175,1.598,.226,.011,.003,.01)
    # Pair of rear exhaust vents recessed in the upper dome.
    for f in [.12,.55]:
        panel(ink,[[tuple(a*(1-t)+b*t for a,b in zip(
            helmet_point(profile[18],pi+d*u,.003),helmet_point(profile[19],pi+d*u,.003)))
            for u in [.35,.49,.63,.77,.91]] for t in [f,f+.24]])

# Crew ID on the left rear quarter, curved to sit flush on the shell.
def badge(c,u0,u1,v0,v1,depth):
    panel(c,[[helmet_point((1.519+v,.154+v*.08,.193-v*.1,.237+v*.21,.001),
                          pi+.7-u0-(u1-u0)*i/6,depth) for i in range(7)] for v in (v0,v1)])
badge(ink,-.26,.26,0,.058,.003)
badge("f3ecd5",-.24,.24,.004,.054,.004)
for u in [-.15,-.026,.127]:
    badge("13181b",u-.022,u+.022,.011,.047,.005)
for v in [.011,.041]:
    badge("13181b",-.15,-.026,v,v+.006,.0055)
badge("13181b",.068,.127,.04,.046,.0055)

helmet_tris=sum(len(f)-2 for f in faces)
print("helmet",helmet_tris)
assert helmet_tris<=2600

suit="48515a"
yoke="c45832"
def suit_ring(y,w,depth,z):
    return [(.39+w*sin(i*tau/16),y,z+depth*cos(i*tau/16)) for i in range(16)]
loft(suit,[suit_ring(*p) for p in [(1.01,.173,.115,.298),(1.24,.213,.132,.298),
                                     (1.325,.226,.134,.307),(1.38,.203,.093,.304)]])
loft(yoke,[suit_ring(*p) for p in [(1.31,.219,.135,.303),(1.35,.226,.13,.31),
                                    (1.389,.19,.109,.303),(1.407,.104,.094,.301)]])
loft("293339",[suit_ring(*p) for p in [(1.382,.126,.101,.292),(1.418,.116,.102,.282),
                                         (1.466,.102,.094,.271)]])
cyl("bb9f6b",.39,1.417,.282,.112,.01,16)
# HANS collar with two curved pads, edge-stitched belts and helmet tethers.
box(D,.39,1.423,.425,.215,.141,.045,.016)
for d in [-1,1]:
    def left(x,y,z):return (.39+d*x,y,z)
    def sleeve(x,y,z,rr):
        return [left(x+rr*cos(i*tau/12),y,z+rr*sin(i*tau/12)) for i in range(12)]
    loft(suit,[sleeve(*p) for p in [(.219,.953,.203,.037),(.223,.983,.2,.066),
        (.225,1.041,.203,.074),(.219,1.082,.218,.07),(.213,1.108,.228,.075),
        (.21,1.227,.273,.078),(.194,1.319,.302,.083),(.176,1.36,.303,.068)]])
    loft(yoke,[sleeve(*p) for p in [(.201,1.277,.284,.082),(.191,1.34,.304,.085),
                                  (.168,1.38,.305,.074),(.151,1.394,.307,.043)]])
    line("ebd9ac",[left(*p) for p in [(.294,1.097,.221),(.29,1.23,.274),
         (.282,1.279,.284),(.276,1.335,.302),(.244,1.381,.306),(.178,1.396,.307)]],.006,6)
    def web(c,path,width):
        panel(c,[[left(x+u,y,z) for u in [-width,width]] for x,y,z in path])
    route=[(.099,1.044,.181),(.107,1.254,.175),(.122,1.362,.196),
           (.132,1.406,.235),(.143,1.41,.317),(.138,1.392,.413),(.115,1.325,.499)]
    web("191e21",route,.047)
    belt=[(x,y+max(0,.011-.004*abs(k-4)),z+.013*min(1,max(-1,k-4))) for k,(x,y,z) in enumerate(route)]
    web("ac3020",belt,.032)
    for edge in [-.026,.026]:
        web("e4945f",[(x+edge,y+.001,z+(.001 if k>=4 else -.001)) for k,(x,y,z) in enumerate(belt)],.0016)
    box("242629",*left(.104,1.209,.142),.077,.054,.014,.005)
    box(W,*left(.104,1.211,.134),.063,.034,.007)
    tube(D,left(.147,1.51,.315),left(.106,1.461,.434),.012,8)
    tube(W,left(.137,1.51,.315),left(.156,1.51,.315),.015,10)
save("driver")
