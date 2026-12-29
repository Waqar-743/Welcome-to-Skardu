extends Node3D
const GROUPS=[0,65,490,615,1778,2130,2480,3070,3560,4180,4430,4965]
const BAMBOO=Color(.5,.32,.13)
const RED=Color(.76,.13,.034)
const WHITE=Color(.84,.79,.64)
const BLUE=Color(.032,.106,.14)
var cloth=ShaderMaterial.new()
var people=ShaderMaterial.new()
var crowd=ShaderMaterial.new()
var batch=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
var rows=[]
var tris=0

func _ready():
	rng.seed=748
	cloth.shader=preload("cloth.gdshader")
	crowd.shader=preload("crowd.gdshader")
	people.shader=preload("people.gdshader")
	for key in ["gate","tea","wool","crowd"]:
		var path="res://event/"+key+".webp"
		if ResourceLoader.exists(path):
			if key=="crowd": crowd.set_shader_parameter("atlas",load(path))
			else: cloth.set_shader_parameter(key,load(path))
	for mat in [cloth,people]: mat.set_shader_parameter("weave",load("res://props/characters/linen.webp"))
	Weather.changed.connect(weather)
	weather(Weather.mode)
	for sector in 10:
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s=sector*500
		var a=Track.pose_at(s,-10).origin
		var b=Track.pose_at(s,10).origin
		if sector==0:
			for foot in [a,b]:
				for i in [-1,1]: beam(foot+Vector3.FORWARD*i*.45,foot+Vector3.UP*6.8+Vector3.FORWARD*i*.45,.16,BAMBOO)
				for j in 7: beam(foot+Vector3.UP*j+Vector3.FORWARD*.45,foot+Vector3.UP*(j+.9)-Vector3.FORWARD*.45,.07,WHITE)
			var left=a+Vector3.UP*4.6
			var right=b+Vector3.UP*4.6
			for section in 3:
				panel(left.lerp(right,section/3.0),left.lerp(right,(section+1)/3.0),2.25,WHITE,[2,1,3][section])
			for i in [-1,1]:
				tent(Track.pose_at(23,i*24),i>0)
				tent(Track.pose_at(49,i*23),i<0)
			park()
		for side in [-1,1]:
			flag(Track.pose_at(s,7*side),3.9,side,RED)
		for k in range(s+20,s+500,20):
			var turn=Track.curvature_at(k)
			if abs(turn)<.0025: continue
			var side=-sign(turn)
			flag(Track.pose_at(k,side*6.5),1.25,side,WHITE)
			if abs(turn)>.009 and k%60==0:
				var t=Track.pose_at(k,side*10)
				beam(t.origin,t*Vector3(0,2,0),.055,BAMBOO)
				var p=t.origin+Vector3.UP*1.05
				var x=t.basis.x*side
				panel(p-x,p+x,1.05,WHITE)
				for j in [-1,1]:
					var q=p+x*j*.46+t.basis.z*.03
					beam(q+x*.3+Vector3.UP*.13,q-x*.2+Vector3.UP*.52,.112,BLUE)
					beam(q+x*.3+Vector3.UP*.91,q-x*.2+Vector3.UP*.52,.112,BLUE)
		for g in GROUPS:
			if g>=s and g<s+500: cluster(g)
		var mesh=batch.commit()
		var node=MeshInstance3D.new()
		node.mesh=mesh
		node.material_override=cloth
		node.visibility_range_end=480
		add_child(node)
		batch.clear()
	spawn_crowd()
	print("Event: ",rows.size()," spectators, ",tris," scenery triangles")

func park():
	if not ResourceLoader.exists("res://vehicles/pickup_lod.res"): return
	var poses={"jeep":[],"pickup":[],"tyre":[]}
	for side in [-1,1]:
		for j in 3:
			var t=Track.pose_at(80+j*7,side*21).rotated_local(Vector3.UP,side*1.1)
			poses["pickup" if j==1 else "jeep"].append(t)
			for i in 4:
				var x=.81 if j==1 else .78
				var z=1.54 if j==1 else 1.18
				poses.tyre.append(t.translated_local(Vector3(x if i%2 else -x,.39,z if i<2 else -z)))
	for key in poses:
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=load("res://vehicles/"+key+"_lod.res")
		mm.instance_count=poses[key].size()
		for i in poses[key].size(): mm.set_instance_transform(i,poses[key][i])
		var node=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.visibility_range_end=150
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat=ShaderMaterial.new()
		mat.shader=load("res://vehicles/finish.gdshader")
		mat.set_shader_parameter("grain",load("res://vehicles/wear.jpg"))
		mat.set_shader_parameter("rubber",key=="tyre")
		mat.set_shader_parameter("sloped",key=="pickup")
		Weather.bind_panorama(mat)
		node.material_override=mat
		add_child(node)

func weather(mode):
	cloth.set_shader_parameter("rain",float(mode==&"rain"))

func _process(_dt):
	if is_instance_valid(World.focus):
		for mat in [people,crowd]: mat.set_shader_parameter("car",World.focus.global_position)

func quad(a,b,c,d,color,kind=0):
	var normal=(b-a).cross(c-a).normalized()
	var v=[a,b,c,d]
	var uv=[Vector2(0,1),Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]
	for i in [0,1,2,0,2,3]:
		batch.set_normal(normal)
		batch.set_uv(uv[i])
		batch.set_uv2(Vector2(kind,0))
		batch.set_color(color)
		batch.add_vertex(v[i])
	tris+=2

func panel(a,b,h,col,kind=0):
	quad(a,b,b+Vector3.UP*h,a+Vector3.UP*h,col,kind)

func beam(a,b,w,col,kind=0):
	var d=(b-a).normalized()
	var x=d.cross(Vector3.RIGHT if abs(d.x)<.8 else Vector3.UP).normalized()*w
	var z=d.cross(x)
	for v in [x,z,-x,-z]:
		var u=d.cross(v)
		quad(a+v+u,a+v-u,b+v-u,b+v+u,col,kind)

func flag(t,h,side,col):
	var p=t.origin
	beam(p,p+Vector3.UP*h,.033,BAMBOO)
	var a=p+Vector3.UP*(h*.55)
	panel(a,a+t.basis.x*side*h*.28,h*.43,col,4)

func tent(t,tea):
	var col=WHITE if tea else RED
	for i in [-1,1]:
		for j in [-1,1]:
			var p=t*Vector3(i*4,0,j*3)
			beam(World.ground(p.x,p.z),p+t.basis.y*2.8,.075,BAMBOO)
		for k in range(-4,4):
			var a=t*Vector3(k,2.8,i*3)
			var b=t*Vector3(k+1,2.8,i*3)
			quad(a,b,t*Vector3(k+1,4,0),t*Vector3(k,4,0),col if k%2 else WHITE)
			panel(a-Vector3.UP*.42,b-Vector3.UP*.42,.42,BLUE if k%2 else RED)
	panel(t*Vector3(-4,0,-3),t*Vector3(4,0,-3),2.4,WHITE,2 if tea else 3)
	beam(t*Vector3(-3,.7,0),t*Vector3(3,.7,0),.38,BAMBOO)
	for i in 5:
		var p=t*Vector3(i*.45,1.08,0)
		beam(p,p+Vector3.UP*.23,.095,WHITE)
	var base=t*Vector3(4.7,.42,0)
	base.y=World.height_at(base.x,base.z)+.42
	beam(base,base+t.basis.z*1.25,.38,RED)
	for i in [0,1]: beam(base+t.basis.z*i,base+t.basis.z*i+Vector3.UP*.7,.08,BLUE)

func cluster(s):
	var side=1 if Track.curvature_at(s)>=0 else -1
	for j in range(-12,13,4):
		var a=Track.pose_at(s+j,11*side).origin
		beam(a,a+Vector3.UP*1.35,.045,BAMBOO)
		if j<12:
			var b=Track.pose_at(s+j+4,11*side).origin
			beam(a+Vector3.UP,b+Vector3.UP,.022,WHITE)
			if j%8==0:
				var first=a if side<0 else b
				var last=b if side<0 else a
				panel(first+Vector3.UP*.12,last+Vector3.UP*.12,.88,WHITE,2 if j else 3)
	for i in 16:
		var at=s-10+(i/4)*5.8+(i%4)*.96+rng.randf_range(-.18,.18)
		var flank=side if abs(Track.curvature_at(at))<.002 else sign(Track.curvature_at(at))
		var t=Track.pose_at(at,flank*rng.randf_range(14.6,17.2))
		if abs(Track.lateral_at(t.origin.x,t.origin.z))<13: continue
		t.basis=Basis.looking_at((Track.pos_at(at)-t.origin)*Vector3(1,0,1),Vector3.UP)
		rows.append(t)
		if i==0: flag(t.translated(t.basis.x*.36),2.35,1,RED)
		if i%4==1:
			var a=t.origin+Vector3.UP*2.12
			beam(a-Vector3.UP,a,.017,BLUE,5)
			for j in 8:
				var x=Vector3.RIGHT.rotated(Vector3.UP,j*PI/4)*.79
				quad(a+Vector3.UP*.28,a+x,a+x.rotated(Vector3.UP,PI/4),a+Vector3.UP*.28,BLUE if j%2 else RED,5)

func spawn_crowd():
	var plane=QuadMesh.new()
	plane.size=Vector2(.81,1.9)
	plane.center_offset=Vector3.UP*.94
	var atlas=crowd.get_shader_parameter("atlas")!=null
	for j in 2:
		var list=[]
		for i in rows.size():
			if (i%16==0)==(j==0): list.append(rows[i])
		var human=j==0 or not atlas
		var mesh=load("res://props/characters/person%d2.res"%[1,3,6,7][j]) if human else plane
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=mesh
		mm.instance_count=list.size()
		for i in list.size():
			var t=list[i]
			t.basis=t.basis.scaled(Vector3.ONE*rng.randf_range(.91,1.06))
			mm.set_instance_transform(i,t)
			var color=Color(["b2a283","516068","805547","84756a"][i%4]) if human else Color((float((i*5+j)%8)+.5)/8,rng.randf_range(.7,1),0)
			mm.set_instance_custom_data(i,color)
		node.multimesh=mm
		node.material_override=people if human else crowd
		add_child(node)

