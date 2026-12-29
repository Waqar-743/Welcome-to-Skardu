"""Driver's station. UV.x outside the atlas tags animated groups."""
def mark(first,group):
    for i in range(first,len(verts)):uv[i]=(group,.82)

def dash_ring(x,y,z,radius,section,n=32):
    loft("292726", [[(x+(radius+offset)*cos(a*tau/n),y+(radius+offset)*sin(a*tau/n),z+depth)
        for offset,depth in section] for a in range(n+1)],False)

# Folded steel face and the padded brow. Passenger grip is on raised standoffs.
box("716558",0,1.121,-.461,1.417,.292,.253,.044)
box("474039",0,1.246,-.477,1.428,.062,.286,.026)
box("514840",-.401,1.129,-.328,.499,.162,.029,.012)
box("938674",-.401,1.129,-.31,.475,.14,.016,.006)
line("2c2924",[(-.6,1.128,-.303),(-.572,1.128,-.232),(-.245,1.128,-.232),(-.217,1.128,-.303)],.019,10)
tube(W,(-.561,1.128,-.232),(-.55,1.128,-.232),.021,10)
for x in [-.662,-.129,.139,.642]:
    for y in [1.021,1.225]:
        tube(S,(x,y,-.337),(x,y,-.319),.009,8)
        box(K,x,y,-.318,.012,.002,.002)
for i in range(4):
    x=-.098+i*.061
    sticker((x,1.148,-.322),(.058,0,0),(0,.019,0),(256*i+1,329,256*i+254,380))
    tube(D,(x,1.108,-.34),(x,1.108,-.312),.019,12)
    tube(S,(x,1.108,-.311),(x,1.091,-.283),.006)
    ball("aa502c" if i==2 else K,x,1.091,-.282,.01,.01,.014,8)
box("272624",.391,1.176,-.352,.476,.263,.143,.053)
box("443e37",.391,1.302,-.348,.469,.047,.188,.021)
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
section=[(.021*cos(i*tau/10),.022*sin(i*tau/10)) for i in range(11)]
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
for d in [-1,1]:
    x=.39+d*.177
    leather="403d39"
    # Short palm behind the knuckle line. Each finger follows the rim curvature.
    ball(leather,x+d*.004,1.103,-.068,.035,.043,.025,12)
    for i in range(4):
        angle=.024+i*.126
        # Roll each cross-section from the back of the hand around the outside.
        rings=[]
        for t,rr in [(-.85,.012),(-.36,.012),(0,.011),(.52,.011),(1.09,.011),
                    (1.61,.011),(2.17,.010),(2.82,.010),(3.4,.009),(3.57,.005)]:
            rings.append([(.39+d*((.18+(.034+rr*cos(u))*sin(t))*cos(angle)-rr*sin(u)*sin(angle)),
                1.08+(.18+(.034+rr*cos(u))*sin(t))*sin(angle)+rr*sin(u)*cos(angle),
                -.112+(.038+rr*cos(u))*cos(t)) for u in [k*tau/8 for k in range(8)]])
        loft(leather,rings)
    tube(leather,(x-d*.008,1.101,-.063),(x-d*.045,1.131,-.086),.022,10,.014)
    tube(leather,(x-d*.045,1.131,-.086),(x-d*.042,1.146,-.111),.014,10,.012)
    ball(leather,x-d*.042,1.146,-.111,.012,.012,.012,8)
    tube(leather,(x,1.096,-.066),(x+d*.026,1.057,-.01),.032,12,.039)
    tube("292827",(x+d*.013,1.076,-.039),(x+d*.026,1.056,-.011),.041,12,.044)
    loft("696459",[[(x+d*(.023+.063*t)+rr*cos(i*tau/12),1.061-.107*t+rr*sin(i*tau/12),-.016+t*.212) for i in range(12)]
        for t,rr in [(0,.042),(.09,.056),(.14,.051),(.22,.058),(.51,.061),(.57,.056),(.68,.066),(1,.068)]])
mark(first,2)
box(D,0,1.705,-.396,.279,.091,.043,.018)
box(S,0,1.705,-.37,.26,.076,.012,.005)
first=len(verts)
box("c3c7c8",0,1.705,-.362,.254,.068,.006)
mark(first,8)
tube(D,(0,1.705,-.41),(0,1.823,-.447),.013)
for i,x in enumerate([-.563,.132]):
    first=len(verts)
    tube(D,(x,1.242,-.609),(x+.302,1.281,-.609),.007,6)
    box(D,x+.307,1.281,-.609,.408,.013,.013)
    mark(first,6+i)
# Bake an occlusion ramp around the footwell, scuttle and binnacle.
for i,(x,z,y) in enumerate(verts):
    shade=.68+.27*min(1,max(0,(y-.98)/.27))-.14*max(0,min(1,(z-.265)/.135))
    if uv.get(i,(0,1))[1]>.64:
        colors[i][:3]=[v*shade for v in colors[i][:3]]
save("cabin")
ball("60594c",.39,1.298,.321,.222,.25,.127,10)
# One continuous full-face shell with a chin guard and a narrow smoked opening.
shell="d5cbb5"
profile=[(1.451,.108,.14,.242),(1.47,.141,.183,.231),(1.518,.15,.192,.237),
    (1.56,.156,.181,.25),(1.644,.157,.18,.253),(1.693,.142,.157,.258),
    (1.733,.106,.115,.261),(1.757,.057,.064,.262),(1.764,.012,.014,.262)]
def helmet_ring(row,angles,extra=0):
    y,rx,rz,z=row
    return [(.39+(rx+extra)*sin(t),y,z-(rz+extra)*cos(t)) for t in angles]
loft(shell,[helmet_ring(row,[i*tau/32 for i in range(32)]) for row in profile])
for y in [1.468,1.682]:
    row=profile[1 if y<1.5 else 5]
    panel("823e25" if y>1.5 else D,[helmet_ring((row[0]+dy,*row[1:]),[i*tau/32 for i in range(33)],.006)
        for dy in [-.009,.009]])
angles=[i*.105 for i in range(-13,14)]
panel("18212a",[helmet_ring(row,angles,ext) for row,ext in [
    ((1.559,.156,.181,.25),.004),((1.596,.157,.181,.252),.009),((1.645,.157,.18,.253),.006)]])
panel(shell,[helmet_ring((y,.157,.18,.253),angles,e) for y,e in [(1.654,.002),(1.648,.046),(1.64,.046)]])
for s in [-1,1]:
    tube("696459",(.39+s*.165,1.397,.32),(.39+s*.225,1.076,.194),.077,8)
    tube("aa4728",(.39+s*.097,1.41,.213),(.39+s*.12,1.079,.211),.027,5)
save("driver")
