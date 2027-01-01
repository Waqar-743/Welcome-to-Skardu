extends "res://event/camp.gd"
## Track station, viewing side, and number of spectators at full detail.
var GROUPS: Array = World.map_data.crowd
var cloth=ShaderMaterial.new()
var crowd=ShaderMaterial.new()
var rng=RandomNumberGenerator.new()
var rows=[]
var sprites
var shadows
var race
var count=0
var parked=[]

func atlas(file):
	var extra="res://event/deosai/"+file
	return load(extra if World.deosai and ResourceLoader.exists(extra) else "res://event/"+file)

func _ready():
	rng.seed=748
	cloth.shader=preload("cloth.gdshader")
	crowd.shader=preload("crowd.gdshader")
	cloth.set_shader_parameter("signs",atlas("signs.webp"))
	crowd.set_shader_parameter("atlas",atlas("crowd.webp"))
	cloth.set_shader_parameter("weave",load("res://props/characters/linen.webp"))
	Weather.changed.connect(weather)
	weather(Weather.mode)
	for sector in Track.checkpoints.size():
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s=Track.checkpoints[sector]
		var end=Track.length if sector==Track.checkpoints.size()-1 else Track.checkpoints[sector+1]
		if World.deosai: load("res://event/deosai/post.gd").warnings(self,s,end)
		if sector==0:
			gate()
			if World.deosai and ResourceLoader.exists("res://event/deosai/post.gd"):
				load("res://event/deosai/post.gd").build(self)
			else:
				tent(Track.pose_at(22,-24).rotated_local(UP,PI*.5),0)
				tent(Track.pose_at(39,24).rotated_local(UP,-PI*.5),1)
				tent(Track.pose_at(55,-24).rotated_local(UP,PI*.5),2)
			park()
		for side in [-1,1]:
			flag(Track.pose_at(s,(Track.half_width+2.)*side),3.9,side,(10+sector if sector<12 else 10) if World.deosai else (10+sector if sector else 20))
		for k in range(int(s)+20,int(end),20):
			var turn=Track.curvature_at(k)
			if abs(turn)<.0025: continue
			var side=-sign(turn)
			flag(Track.pose_at(k,side*(Track.half_width+1.5)),1.25,side,10 if World.deosai else 20)
			if abs(turn)>.009 and k%60==0:
				var t=Track.pose_at(k,side*10)
				beam(t.origin,t*Vector3(0,2,0),.037,BAMBOO)
				var p=t.origin+UP*1.05
				var x=t.basis.x*side
				panel(p-x,p+x,1.05,WHITE)
				for j in [-1,1]:
					var q=p+x*j*.46+t.basis.z*.03
					beam(q+x*.3+UP*.13,q-x*.2+UP*.52,.112,BLUE)
					beam(q+x*.3+UP*.91,q-x*.2+UP*.52,.112,BLUE)
		for g in GROUPS.size():
			if GROUPS[g][0]>=s and GROUPS[g][0]<end: cluster(g)
		var node=MeshInstance3D.new()
		node.mesh=batch.commit()
		node.material_override=cloth
		node.visibility_range_end=360
		add_child(node)
		batch.clear()
	spawn_crowd()
	World.quality_changed.connect(quality)
	quality(World.quality)
	print("Event: ",count," spectators, ",tris," scenery triangles")

func instances(mesh,mat,n,limit=0):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.use_colors=true # Compatibility multiplies vertex colours by stale data without this
	mm.mesh=mesh
	mm.instance_count=n
	for i in n: mm.set_instance_color(i,Color.WHITE)
	var node=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.visibility_range_end=limit
	if mat!=crowd: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=mat
	add_child(node)
	return mm

func park():
	var poses={"jeep":[],"pickup":[],"tyre":[]}
	for j in 3:
		var t=Track.pose_at([39,60,75][j],-20).rotated_local(UP,1.3)
		poses["pickup" if j==1 else "jeep"].append(t)
		for i in 4:
			var x=.81 if j==1 else .78
			var z=1.54 if j==1 else 1.18
			poses.tyre.append(t.translated_local(Vector3(x if i%2 else -x,.39,z if i<2 else -z)))
		if j!=1:
			for i in [-1,1]:
				var seat=t.translated_local(Vector3(.41*i,1.89,.20))
				rows.append([seat,15 if i==1 else 17,-1.0,true])
		parked.append([t,Vector2(1.45,3)])
		var hull=load("res://vehicles/"+("pickup" if j==1 else "jeep")+"_lod.res").get_aabb()
		solid(t,hull.get_center(),hull.size)
	for key in poses:
		var mat=ShaderMaterial.new()
		mat.shader=load("res://vehicles/finish.gdshader")
		mat.set_shader_parameter("grain",load("res://vehicles/wear.jpg"))
		mat.set_shader_parameter("crews",preload("res://event/crews.png"))
		mat.set_shader_parameter("crew_row",0.)
		mat.set_shader_parameter("rubber",key=="tyre")
		mat.set_shader_parameter("sloped",key=="pickup")
		Weather.bind_panorama(mat)
		var mm=instances(load("res://vehicles/"+key+"_lod.res"),mat,poses[key].size(),145)
		for i in poses[key].size(): mm.set_instance_transform(i,poses[key][i])
	var enamel=ShaderMaterial.new()
	enamel.shader=preload("parked.gdshader")
	enamel.set_shader_parameter("enamel",load("res://event/lorry_enamel.jpg"))
	enamel.set_shader_parameter("wear",load("res://props/characters/linen.webp"))
	for key in ["lorry","commuter"]:
		var truck=key=="lorry"
		var mm=instances(load("res://event/"+key+".res"),enamel,1 if truck else 2,145)
		for i in mm.instance_count:
			var t=Track.pose_at(50 if truck else 30+1.35*i,20 if truck else 17).rotated_local(UP,(.91 if truck else .88+i*.26))
			if not truck: t=t.rotated_local(Vector3.BACK,.145)
			mm.set_instance_transform(i,t)
			mm.set_instance_custom_data(i,Color(float(truck),0,0))
			var hull=load("res://event/"+key+".res").get_aabb()
			solid(t,hull.get_center(),hull.size)
			parked.append([t,Vector2(2,5) if truck else Vector2(.5,1.6)])

func weather(mode):
	cloth.set_shader_parameter("rain",float(mode==&"rain"))

func _process(_dt):
	if not race: race=get_tree().get_first_node_in_group("rally_control")
	if race: cloth.set_shader_parameter("seconds",0.0 if race.screen in ["menu","loading","sweep"] else race.elapsed)
	if is_instance_valid(World.focus):
		crowd.set_shader_parameter("car",World.focus.global_position)

func cluster(g):
	var s=GROUPS[g][0]
	var side=GROUPS[g][1]
	var n=int(GROUPS[g][2])
	solid(Track.pose_at(s,15*side),UP*.4,Vector3(6.9,3,17.5)) # fence and everyone behind it
	for j in range(-8,9,4):
		var a=Track.pose_at(s+j,11.6*side).origin
		beam(a,a+UP*1.23,.025,BAMBOO)
		if j<8:
			var b=Track.pose_at(s+j+4,11.6*side).origin
			beam(a+UP,b+UP,.011,WHITE)
			if j in [-8,4]:
				banner((a if side<0 else b)+UP*.21,(b if side<0 else a)+UP*.21,.78,2+posmod(g*3+j/4,8),.08)
	# Small front-row gatherings with sight lines for those on the rugs.
	var seated=g%3==0
	var family=g%2==0
	var cols=ceili(n/4.)
	for i in n:
		var row=i/cols
		var col=i%cols
		var station=s+(col-cols*.5)*1.02+row*.23+rng.randf_range(-.14,.14)
		var t=Track.pose_at(station,side*(14.48+.93*row+rng.randf_range(-.14,.14)))
		var heading=Track.pos_at(station-1.6)-t.origin
		t.basis=Basis.looking_at(heading*Vector3(1,0,1),UP)
		var pose=[0,2,3,4,5,12,13,14,1][(g*5+col*5+row*2)%9]
		if family and col<3 and row>0: pose=6+posmod(g+col*2+row,6)
		if seated and row==0 and col<3:
			pose=15+col
			var x=t.basis.x*.54
			var z=t.basis.z*.55
			var p=t.origin+UP*.027
			quad(ground(p-x-z)+UP*.025,ground(p+x-z)+UP*.025,ground(p+x+z)+UP*.025,ground(p-x+z)+UP*.025,Color(1,0,0),24)
			t.origin.y+=.026
		if i==cols-1 and g in [0,1,4,14]:
			rows.append([t,[2,12,3,13][g%4],0.0,false])
			flag(t.translated(t.basis.x*.36),2.32,1,10 if World.deosai else 20)
		else:
			var priority=float(posmod(col*5+row*3,cols*4))/(cols*4)
			if pose>=15 or (row==1 and col%3==0): priority*=.25
			rows.append([t,pose,priority,false])
			if row==1 and col%3==0: umbrella(t.origin)

func umbrella(p):
	var a=p+UP*2.08
	beam(a-UP,a,.013,BLUE,23)
	for j in 8:
		var x=Vector3.RIGHT.rotated(UP,j*PI/4)*.78
		quad(a+UP*.28,a+x,a+x.rotated(UP,PI/4),a+UP*.28,BLUE if j%3 else RED,23)

func spawn_crowd():
	var plane=QuadMesh.new()
	plane.size=Vector2.ONE
	plane.center_offset=UP*.485
	rows.sort_custom(func(a,b):return a[2]<b[2])
	sprites=instances(plane,crowd,rows.size())
	# Same terrain projection as vehicle contacts, in one extra draw.
	var patch=PlaneMesh.new()
	patch.subdivide_depth=2
	patch.subdivide_width=2
	var contact=ShaderMaterial.new()
	contact.shader=load("res://world/contact.gdshader")
	contact.set_shader_parameter("heights",World.height_texture())
	contact.set_shader_parameter("fine",World.fine_texture())
	shadows=instances(patch,contact,parked.size()+rows.size())
	var slot=0
	for p in parked:
		add_shadow(slot,p[0],p[1])
		slot+=1
	for i in rows.size():
		var item=rows[i]
		var t=item[0]
		var pose=item[1]
		var size=1.76
		if pose in [1,9,14]: size=1.32
		if pose in [2,4]: size=2.01
		if pose>=15: size=.92 if pose!=17 else .76
		size*=rng.randf_range(.95,1.05)
		t.basis=t.basis.scaled_local(Vector3(size,size,1))
		sprites.set_instance_transform(i,t)
		var hue=[Vector3(1,.97,.91),Vector3(.92,.97,1),Vector3(.99,1,.94),Vector3(1,.93,.93)][i%4]
		sprites.set_instance_custom_data(i,Color((pose+.5)/18.,hue.x,hue.y,hue.z))
		add_shadow(slot+i,item[0],Vector2(.59,.45))

func add_shadow(slot,t,size):
	t.basis=t.basis.scaled_local(Vector3(size.x,1,size.y))
	shadows.set_instance_transform(slot,t)
	shadows.set_instance_custom_data(slot,Color(.035,.60,0))

func quality(level):
	count=mini([120,220,300][level],rows.size())
	sprites.visible_instance_count=count
	shadows.visible_instance_count=count+parked.size()
