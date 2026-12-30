extends Node3D
## Static camp details share the sector mesh, shader and atlas with the race furniture.
const BAMBOO=Color(.5,.32,.13)
const RED=Color(.76,.13,.034)
const WHITE=Color(.84,.79,.64)
const BLUE=Color(.062,.165,.21)
const STEEL=Color(.51,.52,.51)
const BLACK=Color(.045,.058,.065)
const UP=Vector3.UP
var batch=SurfaceTool.new()
var tris=0
var body

## An unseen box that stops cars. Centre and size are in the frame of t.
func solid(t,centre,size):
	if not body:
		body=StaticBody3D.new()
		body.collision_layer=2
		body.collision_mask=0
		add_child(body)
	var c=CollisionShape3D.new()
	c.shape=BoxShape3D.new()
	c.shape.size=size
	body.add_child(c)
	c.transform=Transform3D(t.basis.orthonormalized(),t*centre)

func quad(a,b,c,d,color,kind=0,u=0.0,v=1.0):
	var normal=(b-a).cross(c-a).normalized()
	var points=[a,b,c,d]
	var uv=[Vector2(u,1),Vector2(v,1),Vector2(v,0),Vector2(u,0)]
	for i in [0,2,1,0,3,2]:
		batch.set_normal(normal)
		batch.set_uv(uv[i])
		batch.set_uv2(Vector2(kind,0))
		batch.set_color(color)
		batch.add_vertex(points[i])
	tris+=2

func panel(a,b,h,col,kind=0):
	quad(a,b,b+UP*h,a+UP*h,col,kind)

func beam(a,b,w,col,kind=0):
	var d=(b-a).normalized()
	var x=d.cross(Vector3.RIGHT if abs(d.x)<.8 else UP).normalized()*w
	var z=d.cross(x)
	for v in [x,z,-x,-z]:
		var u=d.cross(v)
		quad(a+v+u,a+v-u,b+v-u,b+v+u,col,kind)

func tube(a,b,r,col,r2=-1.0,sides=6):
	var d=(b-a).normalized()
	var axis=d.cross(Vector3.RIGHT if abs(d.x)<.8 else UP).normalized()
	var end=r if r2<0 else r2
	for i in sides:
		var x=axis.rotated(d,TAU*i/sides)
		var y=axis.rotated(d,TAU*(i+1)/sides)
		quad(a+x*r,a+y*r,b+y*end,b+x*end,col)

func block(t,x,y,z,w,h,d,col):
	var a=t*Vector3(x-w*.5,y,z-d*.5)
	var b=a+t.basis.x*w
	var c=b+t.basis.z*d
	var e=c-t.basis.x*w
	var up=t.basis.y*h
	quad(a+up,e+up,c+up,b+up,col)
	for pair in [[a,b],[b,c],[c,e],[e,a]]:
		quad(pair[0],pair[1],pair[1]+up,pair[0]+up,col)

func ground(p):
	return World.ground(p.x,p.z)

func banner(a,b,h,kind,dip):
	var dir=(b-a).normalized().cross(UP)
	var x=a
	for i in 14:
		var f=(i+1)/14.0
		var y=a.lerp(b,f)+sin(f*PI)*(dir*(.065*sin(f*29.))-UP*dip)
		quad(x,y,y+UP*h,x+UP*h,WHITE,kind,i/14.0,f)
		x=y

func gate():
	var t=Track.pose_at(0)
	var x=t.basis.x
	var z=t.basis.z
	var a=Track.pose_at(0,-10).origin
	var b=Track.pose_at(0,10).origin
	for foot in [a,b]:
		var frame=Transform3D(t.basis,foot)
		solid(frame,Vector3(0,3,0),Vector3(.3,7,1.1))
		for k in [-1,1]: solid(frame,Vector3(0,.2,k*3.7),Vector3(.9,.8,1))
		for k in [-1,1]:
			var p=foot+z*k*.48
			tube(ground(p)-UP*.08,p+UP*7.1,.055,STEEL)
			var anchor=ground(foot+z*k*3.7)
			beam(p+UP*6.8,anchor,.014,WHITE)
			for j in 3:
				var bag=anchor+x*(j-1)*.25+UP*(.11 if j!=1 else .26)
				tube(bag-z*.38,bag+z*.38,.19,BAMBOO,.15,8)
				tube(bag+z*.38,bag+z*.48,.15,BAMBOO,.02,8)
				tube(bag-z*.38,bag-z*.48,.19,BAMBOO,.02,8)
		for i in 8:
			var base=foot+UP*i*.86
			beam(base+z*.48,base-z*.48,.028,STEEL)
			beam(base+z*.48,base-z*.48+UP*.86,.023,STEEL)
			beam(base-z*.48,base+z*.48+UP*.86,.023,RED)
	for j in [4.9,6.75,7.1]:
		tube(a+UP*j,b+UP*j,.053,STEEL)
	for i in 40:
		beam(a.lerp(b,i*.025)+UP*(6.75+.35*(i%2)),a.lerp(b,(i+1)*.025)+UP*(7.1-.35*(i%2)),.022,STEEL)
	for i in 3:
		var offset=UP*4.84+z*.55
		banner(a.lerp(b,i/3.)+offset,a.lerp(b,(i+1)/3.)+offset,1.96,[3,1,4][i],.19)
	var middle=(a+b)*.5+UP*4.12+z*.59
	for k in [-1,1]:
		var p=middle+x*1.2*k
		beam(p,p+UP*1.0,.032,BLACK)
	panel(middle-x*1.2,middle+x*1.2,.62,BLACK,22)

func flag(t,h,side,kind):
	var a=ground(t.origin)
	var dir=t.basis.x*side
	# The old 44 mm shaft fell between shadow texels on Medium. A broad
	# planted end tapers towards the cloth, still just four faces.
	tube(a-UP*.12,a+UP*h,.079 if h>3. else .068,BAMBOO,.048,4)
	var top=a+UP*h*.98
	var bottom=a+UP*h*.49
	for i in 5:
		var f=(i+1)*.2
		var next_top=a+UP*h*(.98-f*.05)+dir*h*.34*f
		var next_bottom=a+UP*h*(.49+.13*f)+dir*h*.34*f
		quad(bottom,next_bottom,next_top,top,WHITE,kind,i*.2,f)
		bottom=next_bottom
		top=next_top

func tent(t,style):
	# Local +Z is the open frontage.
	var x=t.basis.x
	var z=t.basis.z
	var up=t.basis.y
	solid(t,Vector3(0,.5,2),Vector3(4.3,1.1,1))
	solid(t,Vector3(0,1.2,-3),Vector3(8,2.6,.2))
	solid(t,Vector3(2.85,.3,.96),Vector3(.9,.8,2.2))
	solid(t,Vector3(-3.15,.5,.56),Vector3(.8,1,1.6))
	solid(t,Vector3(5.4,.4,1),Vector3(1.2,.9,.8))
	for side in [-1,1]:
		for end in [-1,1]:
			solid(t,Vector3(side*4,1.3,end*3),Vector3(.12,3,.12))
			var p=t*Vector3(side*4,0,end*3)
			tube(ground(p)-UP*.08,p+up*2.86,.038,BAMBOO)
			beam(p+up*2.77,ground(p+x*side*.85+z*end*.85),.012,WHITE)
		for i in 32:
			var a=i*.25-4.
			var b=a+.25
			var drop=.07*sin(PI*i*.5)
			var drop_b=.07*sin(PI*(i+1)*.5)
			var left=t*Vector3(a,2.74+drop,side*3)
			var right=t*Vector3(b,2.74+drop_b,side*3)
			var col=[RED,BLUE,WHITE][style] if (i/4)%2 else WHITE
			var lmid=t*Vector3(a,3.07+drop*.6,side*1.45)
			var rmid=t*Vector3(b,3.07+drop_b*.6,side*1.45)
			quad(left,right,rmid,lmid,col)
			quad(lmid,rmid,t*Vector3(b,3.95,0),t*Vector3(a,3.95,0),col)
			quad(left-up*(.24+.16*sin(PI*(i%4)/4.)),right-up*(.24+.16*sin(PI*((i+1)%4)/4.)),right,left,Color(1,0,0),25,i%4*.25,(i%4+1)*.25)
		beam(t*Vector3(side*4,2.71,-3),t*Vector3(side*4,3.95,0),.03,BAMBOO)
		beam(t*Vector3(side*4,2.71,3),t*Vector3(side*4,3.95,0),.03,BAMBOO)
	beam(t*Vector3(-4,3.95,0),t*Vector3(4,3.95,0),.034,BAMBOO)
	banner(t*Vector3(-4,.35,-3),t*Vector3(4,.35,-3),2.27,[3,6,9][style],.16)
	var post=t*Vector3(-4.1,0,2.5)
	tube(ground(post),post+UP*4.65,.038,STEEL)
	for side in [-1,1]:
		var stem=post+UP*4.35
		var tip=stem+(x*side+z)*.45
		tube(stem,tip,.075,STEEL,.29,9)
		tube(tip,stem+(x*side+z)*.33,.28,BLACK,.065,9)
	# Table, kettle, stove and enamel cups.
	block(t,0,.89,2,4.3,.08,.96,BAMBOO)
	for j in [-1,1]:
		for k in [-1,1]:
			var foot=t*Vector3(j*1.94,.9,2+.37*k)
			beam(ground(foot),foot,.042,BLUE)
	block(t,-1.4,.97,2,.64,.18,.56,RED)
	var pot=t*Vector3(-1.4,1.15,2)
	tube(pot,pot+up*.25,.23,STEEL,.19,10)
	tube(pot+up*.25,pot+up*.3,.19,STEEL,.05,10)
	tube(pot+x*.16+up*.09,pot+x*.42+up*.31,.075,STEEL,.034)
	for i in 7:
		var a=PI*i/7
		var b=PI*(i+1)/7
		beam(pot+up*.21+(x*cos(a)+up*sin(a))*.23,pot+up*.21+(x*cos(b)+up*sin(b))*.23,.019,BLACK)
	for j in 7:
		var p=t*Vector3(-.55+j*.27,.97,2.17)
		tube(p,p+up*.128,.051,WHITE,.068)
		tube(p+up*.12,p+up*.13,.069,BLUE)
	for j in 3:
		var p=t*Vector3(2.85,0,1.7-j*.74)
		var base=Transform3D(t.basis,ground(p))
		for k in 4: block(base,0,k*.131,0,.86,.096,.65,BAMBOO)
		for k in [-1,1]: block(base,k*.32,0,.34,.07,.5,.06,BLUE)
	for j in 2:
		var p=ground(t*Vector3(-3.15,0,1-j*.88))
		tube(p,p+up*.98,.342,BLUE,.342,10)
		for height in [.16,.8,.96]: tube(p+up*height,p+up*(height+.035),.36,STEEL)
		tube(p+up*.98,p+up*.99,.34,BLUE,.001,10)
	chair(t.translated_local(Vector3(.2,0,.66)))
	chair(t.translated_local(Vector3(3.4,0,3.9)).rotated_local(UP,-.56))
	charpai(t.translated_local(Vector3(-1.75,0,4.2)))
	generator(t.translated_local(Vector3(5.4,0,1)))

func chair(t):
	t.origin=ground(t.origin)
	block(t,0,.43,0,.56,.065,.56,WHITE)
	for j in [-1,1]:
		for k in [-1,1]:
			var p=t*Vector3(.216*j,.45,.21*k)
			beam(p,ground(t*Vector3(.26*j,0,.26*k)),.027,WHITE)
		beam(t*Vector3(.26*j,.66,.2),t*Vector3(.26*j,.66,-.26),.025,WHITE)
		beam(t*Vector3(.26*j,.66,.2),t*Vector3(.26*j,.44,.2),.024,WHITE)
	for j in range(-2,3): beam(t*Vector3(.117*j,.45,-.24),t*Vector3(.117*j,1,-.35),.038,WHITE)
	block(t,0,.93,-.34,.55,.12,.075,WHITE)

func charpai(t):
	t.origin=ground(t.origin)
	for j in [-1,1]:
		for k in [-1,1]:
			var p=t*Vector3(j,.54,k*.48)
			tube(ground(p),p,.041,BAMBOO,.075)
		beam(t*Vector3(1,.48,j*.48),t*Vector3(-1,.48,j*.48),.053,BAMBOO)
		beam(t*Vector3(j,.48,.48),t*Vector3(j,.48,-.48),.05,BAMBOO)
	quad(t*Vector3(-1,.48,.48),t*Vector3(1,.48,.48),t*Vector3(1,.48,-.48),t*Vector3(-1,.48,-.48),Color(1,0,0),24)
	for i in 24: beam(t*Vector3(i*.08-.94,.54,.5),t*Vector3(i*.08-.94,.54,.35),.012,WHITE)

func generator(t):
	t.origin=ground(t.origin)
	block(t,0,.53,0,1,.17,.61,RED)
	block(t,0,.08,0,.95,.43,.58,BLACK)
	for k in [-1,1]:
		for j in [-1,1]: beam(t*Vector3(k*.56,0,j*.34),t*Vector3(k*.56,.76,j*.34),.029,STEEL)
		for h in [.035,.75]: beam(t*Vector3(-.56,h,k*.34),t*Vector3(.56,h,k*.34),.029,BLACK)
		var can=t.translated_local(Vector3(k*.24,0,.74))
		can.origin=ground(can.origin)
		block(can,0,0,0,.4,.48,.22,RED)
		beam(can*Vector3(-.12,.52,0),can*Vector3(.1,.52,0),.032,BLACK)
		for side in [-1,1]: beam(can*Vector3(.15*side,.07,.12),can*Vector3(-.15*side,.41,.12),.016,BAMBOO)
	tube(t*Vector3(0,.32,.29),t*Vector3(0,.32,.35),.18,STEEL,.15,10)
	for i in 5: block(t,0,.21+.05*i,.36,.24,.024,.04,BLACK)
	var p=t*Vector3(-.45,.32,.23)
	for i in 13:
		var q=ground(t*Vector3(-.46-i*.28,0,.42+.32*sin(i*.84)))+UP*.016
		beam(p,q,.013,BLACK)
		p=q
