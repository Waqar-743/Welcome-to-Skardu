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
    # Palm, a sewn reinforcement patch, four curling fingers and an opposed thumb.
    ball("403832",x+d*.009,1.112,-.076,.043,.062,.038,12)
    ball("916441",x+d*.006,1.117,-.044,.032,.046,.011,12)
    for i in range(3):
        y=1.096+i*.019
        tube("352920",(x+d*.013,y,-.032),(x+d*.033,y+.003,-.039),.002,5)
    for i in range(4):
        y=1.084+i*.021
        xx=x+d*(.011-.004*i)
        tip=xx-d*.025
        line("614934",[(xx+d*.018,y,-.067),(xx+d*.024,y,-.114),(xx+d*.01,y,-.139),(tip,y,-.132),(tip-d*.006,y,-.112)],.011,7)
        ball("ae8558",xx+d*.024,y,-.064,.016,.009,.022,8)
        ball("493931",tip-d*.006,y,-.111,.011,.01,.013,8)
    tube("624833",(x-d*.011,1.104,-.061),(x-d*.043,1.147,-.085),.019,9,.013)
    ball("8a6a45",x-d*.043,1.147,-.085,.014,.015,.018,8)
    tube("353130",(x,1.105,-.079),(x+d*.028,1.05,-.012),.036,10,.043)
    tube("997041",(x+d*.02,1.069,-.029),(x+d*.026,1.059,-.018),.045,10)
    loft("696459",[[(x+d*(.023+.063*t)+r*cos(i*tau/12),1.061-.107*t+r*sin(i*tau/12),-.016+t*.212) for i in range(12)]
        for t,r in [(0,.042),(.09,.056),(.14,.051),(.22,.058),(.51,.061),(.57,.056),(.68,.066),(1,.068)]])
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
ball("b6aa92",.39,1.6,.269,.153,.166,.181,14)
for side in [-1,1]:
    tube(K,(.39+side*.144,1.592,.252),(.39+side*.158,1.592,.252),.04,12)
    tube(W,(.39+side*.158,1.592,.252),(.39+side*.163,1.592,.252),.019,8)
    tube("915338",(.39+side*.069,1.717,.173),(.39+side*.069,1.744,.357),.012)
ball("172432",.39,1.61,.164,.152,.082,.104,12)
for s in [-1,1]:
    tube("696459",(.39+s*.165,1.397,.32),(.39+s*.225,1.076,.194),.077,8)
    tube("aa4728",(.39+s*.097,1.41,.213),(.39+s*.12,1.079,.211),.027,5)
save("driver")
