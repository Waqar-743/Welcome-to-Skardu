extends RefCounted
## Fold the buildings and guy lines into the existing start sector.
const UP := Vector3.UP
const WOOD := Color(.52,.356,.218)
const CANVAS := Color(.77,.68,.516)
const PINE := Color(.408,.562,.466)
const IRON := Color(.183,.212,.198)
const INK := Color(.047,.056,.054)
const GLASS := Color(.48,.626,.691)
const ROPE := Color(.73,.667,.495)


static func build(c) -> void:
	_shelter(c, Track.pose_at(24.,-26.).rotated_local(UP, PI*.47), CANVAS)
	_shelter(c, Track.pose_at(57.,-26.).rotated_local(UP, PI*.54), Color(.49,.39,.272))
	var t := Track.pose_at(15.,25.).rotated_local(UP, -PI*.54)
	# A low timber hut on stone footings, with a corrugated overhanging roof.
	c.solid(t, Vector3(0,1.4,0), Vector3(5.2,3.25,3.9))
	c.block(t,0,-.45,0,5.32,.78,3.98,IRON)
	c.block(t,0,.33,0,5.2,2.58,3.88,PINE)
	for i in 15:
		c.block(t,0,.35+i*.16,0,5.24,.13,3.91,PINE.lightened(.024 if i%3 else .01))
	for x in [-2.56,-.6,.6,2.56]:
		c.block(t,x,.33,2.0,.13,2.57,.14,WOOD)
	c.block(t,0,.32,1.97,1.11,2.31,.07,INK)
	c.block(t,0,1.41,2.02,.82,.88,.06,GLASS)
	for i in 3:
		c.block(t,0,.09*i,2.5-.16*i,1.8,.12,1.1-.18*i,IRON)
	for side in [-1,1]:
		var x: float = 1.56*side
		c.block(t,x,1.11,1.99,1.61,1.33,.1,WOOD)
		c.block(t,x,1.16,2.05,1.46,1.20,.04,GLASS)
		c.block(t,x,1.07,2.04,1.79,.09,.29,CANVAS)
		c.block(t,x,1.16,2.09,.065,1.2,.06,CANVAS)
		c.block(t,x,1.75,2.09,1.51,.058,.06,CANVAS)
		c.block(t,x,.96,2.02,1.48,.09,.14,WOOD)
		c.block(t,x,2.45,2.03,1.78,.09,.19,WOOD)
		var a := t*Vector3(3.05*side,2.86,-2.32)
		var b := t*Vector3(3.05*side,2.86,2.76)
		var top := t*Vector3(0,3.94,-2.32)
		var ridge := t*Vector3(0,3.94,2.76)
		c.quad(a,b,ridge,top,IRON)
		for i in 22:
			c.beam(a.lerp(b,i/21.),top.lerp(ridge,i/21.),.026,IRON.lightened(.06))
		c.beam(b,ridge,.076,WOOD)
		for z in [-1.93,1.93]:
			c.quad(t*Vector3(0,2.89,z),t*Vector3(2.6*side,2.89,z),t*Vector3(0,3.89,z),t*Vector3(0,3.89,z),PINE)
	c.panel(t*Vector3(-1.63,2.57,2.2),t*Vector3(1.63,2.57,2.2),.82,c.WHITE,2)
	c.tube(t*Vector3(1.8,2.8,0),t*Vector3(1.8,4.24,0),.106,IRON)
	c.tube(t*Vector3(1.8,4.24,0),t*Vector3(1.8,4.31,0),.17,INK)
	# Painted barrier arm stowed upright, away from the driving line.
	var at := Track.pose_at(5.,8.)
	c.solid(at,UP*.57,Vector3(.55,1.2,.48))
	c.block(at,0,-.05,0,.55,1.25,.48,IRON)
	for j in 9:
		c.block(at,.09,1.18+j*.39,.15,.165,.39,.135,c.RED if j%2 else c.WHITE)


# A broad woven roof with two short ridge props. The fly sags between lashings.
static func _shelter(c, t: Transform3D, tint: Color) -> void:
	c.solid(t,Vector3(0,1,0),Vector3(7.6,2.3,5.0))
	for side in [-1,1]:
		var foot := t*Vector3(0,0,2.42*side)
		var top := t*Vector3(0,2.82,2.42*side)
		c.tube(c.ground(foot)-UP*.07,top,.066,WOOD,.048)
		var prev: Vector3
		var ridge: Vector3
		for j in 13:
			var u := float(j)/12.
			var scallop := .09*absf(sin(u*PI*3.))
			var corner := t*Vector3(3.83*side,1.23-scallop,lerpf(-2.46,2.46,u))
			var peak := t*Vector3(0,2.73-.21*sin(u*PI),lerpf(-2.46,2.46,u))
			if j:
				c.quad(prev,corner,peak,ridge,tint.lightened(.02*(j%3)))
				c.quad(c.ground(prev)-UP*.04,c.ground(corner)-UP*.04,corner,prev,tint.darkened(.17))
			if j%4==0:
				var peg: Vector3 = c.ground(t*Vector3(side*4.84,0,lerpf(-2.94,2.94,u)))
				c.beam(peg,corner,.014,ROPE)
				c.beam(corner+UP*.018,peak+UP*.018,.024,tint.darkened(.29))
				c.beam(peg-UP*.05,peg+UP*.17,.032,WOOD)
				c.beam(c.ground(corner),corner+UP*.04,.04,WOOD)
			prev = corner
			ridge = peak
		for z in [-2.46,2.46]:
			var opening := .83 if z>0. else 0.
			var a := t*Vector3(opening*side,0,z)
			var b := t*Vector3(3.83*side,0,z)
			c.quad(c.ground(a)-UP*.05,c.ground(b)-UP*.05,b+UP*1.23,a+UP*2.4,tint.darkened(.08))
			c.quad(a+UP*2.4,b+UP*1.23,t*Vector3(0,2.73,z),t*Vector3(0,2.45,z),tint)
		# Two contrasting woven bands and a rolled-up flap on the entrance.
		var edge := t*Vector3(side*.84,0,2.49)
		c.beam(c.ground(edge),edge+UP*2.42,.033,tint.darkened(.34))
		for h in [.34,.45]:
			c.beam(edge+UP*h,t*Vector3(side*3.82,h,2.49),.024,Color(.36,.145,.088))
		c.tube(t*Vector3(side*2.6,.32,2.9),t*Vector3(side*1.2,.32,2.9),.31,WOOD,.29,8)
	c.tube(t*Vector3(-.85,2.43,2.5),t*Vector3(.85,2.43,2.5),.118,tint.darkened(.27),.13,8)
	c.block(t,0,-.05,.85,2.,2.42,.09,INK)
	c.block(t,0,.034,2.75,1.61,.059,1.31,Color(.56,.133,.057))


# A painted board 78 m ahead of each obstacle. The driver can see the warning
# even when the water or the apex is hidden behind the next brow.
static func warnings(c, start: float, end: float) -> void:
	for key in ["fords","boulders","mud","washboard","hairpins","exposed"]:
		for area in World.map_data[key]:
			var station := float(area.s0 if area is Dictionary else area)
			var s := fposmod(station-78.,Track.length)
			if s<start or s>=end:
				continue
			var t := Track.pose_at(s,Track.half_width+2.25)
			var p := t.origin+UP*.81
			var x := t.basis.x
			var z := t.basis.z
			c.beam(t.origin-UP*.1,p+UP*1.4,.049,c.BAMBOO)
			c.panel(p-x*.78,p+x*.78,1.56,c.RED)
			p += z*.032+UP*.114
			c.panel(p-x*.67,p+x*.67,1.33,c.WHITE)
			p += z*.075
			match key:
				"fords","washboard":
					var rows := 2 if key=="fords" else 1
					for row in rows:
						for j in 4:
							var a := p+x*(-.5+.25*j)+UP*(.46+.36*row)
							c.beam(a+UP*.17*(j%2),a+x*.25+UP*.17*((j+1)%2),.066,INK)
				"boulders","mud":
					for j in 3:
						var a := p+x*(-.33+.3*j)+UP*(.34+.24*((j+1)%2))
						c.beam(a,a+x*.22+UP*(.32 if key=="boulders" else .12),.117,INK)
				"hairpins":
					if Track.curvature_at(station)<0.:
						x = -x
					var a := p-x*.33+UP*.95
					c.beam(a-UP*.7,a,.087,INK)
					c.beam(a,a+x*.66,.087,INK)
					c.beam(a+x*.66,a+x*.66-UP*.33,.087,INK)
					c.beam(a+x*.45-UP*.32,a+x*.66-UP*.51,.08,INK)
					c.beam(a+x*.87-UP*.32,a+x*.66-UP*.51,.08,INK)
				"exposed":
					for side in [-1,1]:
						c.beam(p+x*.46*side+UP*.23,p+x*.16*side+UP*1.07,.083,INK)
			if key=="fords":
				for side in [-1,1]:
					for edge in [area.s0,area.s1]:
						var pole := Track.pose_at(edge,(Track.half_width+.88)*side).origin
						for j in 6:
							c.beam(pole+UP*(.29*j-.11),pole+UP*(.29*j+.18),.069,c.RED if j%2 else c.WHITE)
