extends Node3D
## Low alpine vegetation lives in strips across the jeep track. One scissored
## draw per visible strip. A separate small batch animates the wildlife.
const HERE := "res://props/deosai/"
var _homes := PackedVector3Array()
var _dives := PackedFloat32Array()
var _bear := Vector3.ZERO
var _escape := Vector3.ZERO
var _startle := 0.
var _animals: MultiMesh
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not ResourceLoader.exists(World.data_path("leaves.webp")):
		set_process(false)
		return
	_rng.seed = 84023
	var plant := QuadMesh.new()
	var green := _material("sedge","leaves")
	green.set_shader_parameter("reach", Settings.DEOSAI_REACH)
	plant.material = green
	for start in range(0,ceili(Track.length),100):
		_islands(plant,start)
	_birds()
	_wildlife()


func _material(shader: String, texture: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE+shader+".gdshader")
	m.set_shader_parameter("atlas",load(World.data_path(texture+".webp")))
	return m


func _batch(mesh: Mesh, count: int, reach: float) -> MultiMesh:
	var batch := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	batch.multimesh = mm
	batch.extra_cull_margin = 2.
	batch.visibility_range_end = reach
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(batch)
	return mm


func _dry(p: Vector3) -> bool:
	return not World.is_water(p.x,p.z) and p.y>World.water_y(p.x,p.z)+.07


func _islands(mesh: Mesh, start: int) -> void:
	var buffer := PackedFloat32Array()
	for i in Settings.DEOSAI_CLUMPS:
		var s := lerpf(start,minf(start+100,Track.length),_rng.randf())
		var side := -1. if _rng.randf()<.5 else 1.
		var x := side*(Track.half_width+.62+26.*pow(_rng.randf(),3.75))
		var centre := Track.pose_at(s,x).origin
		if not _dry(centre):
			continue
		var wet := centre.y-World.water_y(centre.x,centre.z)<2.
		var kind := 0 if wet or _rng.randf()<.68 else 1
		if _rng.randf()<.31:
			kind = 2 if wet or sin(s*.073+side)>.0 else 3
		var d := Track.dir_at(s)
		for j in _rng.randi_range(6,11):
			var p := centre + d*_rng.randfn()*1.76 + Vector3(-d.z,0,d.x)*_rng.randfn()*.58
			if absf(Track.lateral_at(p.x,p.z)) < Track.half_width+.34:
				continue
			p.y = World.height_at(p.x,p.z)
			if not _dry(p):
				continue
			var n := World.normal_at(p.x,p.z)
			var slope := -.5/maxf(n.y,.5)
			var h := _rng.randf_range(.103,.223)
			if wet or kind==3:
				h *= 1.54
			var w := h*_rng.randf_range(1.17,2.34) if kind<2 else h*_rng.randf_range(1.,1.64)
			var tile := kind if j%3!=2 else 0
			var shade := .8*(1.-World.sun_at(p.x,p.z))
			buffer.append_array(PackedFloat32Array([w,0,0,p.x,0,h,0,p.y-.024,0,0,w,p.z,
					float(tile)+shade,_rng.randf(),.5+n.x*slope,.5+n.z*slope]))
	if not buffer.is_empty():
		@warning_ignore("integer_division")
		var mm := _batch(mesh,buffer.size()/16,Settings.DEOSAI_REACH+58.)
		mm.buffer = buffer


func _birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		var shoulder := Vector3(side*.24,.034,.06)
		var tip := Vector3(side*.62,0,-.105)
		for p: Vector3 in [Vector3(0,0,.21),Vector3(0,0,-.24),shoulder,
				shoulder,Vector3(0,0,-.12),tip,shoulder,tip,Vector3(side*.39,0,.08)]:
			st.add_vertex(p)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(HERE+"chough.gdshader")
	mesh.surface_set_material(0,mat)
	var birds := _batch(mesh,8,0.)
	for i in 8:
		var home := Track.pos_at(2420. if i<5 else 5080.)
		var p := home+Vector3(_rng.randfn()*10.,_rng.randf_range(23.,46.),_rng.randfn()*8.)
		birds.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
		birds.set_instance_custom_data(i,Color(_rng.randf_range(.0,TAU),0,0))


func _wildlife() -> void:
	# The 60 m mask saturates. Check the whole circuit, including switchbacks,
	# and reserve another 24 m for the bear's escape up the slope.
	for i in 48:
		var s := 2170.+i*113.
		var side := -1. if i%2 else 1.
		var p := Track.pose_at(s,side*(maxf(104.,Settings.DEOSAI_BEAR_GAP)+12.)).origin
		if not _dry(p) or p.y<Track.pos_at(s).y+2. or Track.locate(p).distance<105.:
			continue
		var away := (p-Track.pos_at(s)).normalized()
		var end := World.ground(p.x+away.x*22.,p.z+away.z*22.)
		if _dry(end):
			_bear = p
			_escape = end
			break
	for s in range(186,int(Track.length),269):
		var p := Track.pose_at(s,(-1. if _rng.randf()>.5 else 1.)*_rng.randf_range(7.1,12.)).origin
		if _dry(p) and absf(Track.lateral_at(p.x,p.z))>6. and World.rocks_near(p.x,p.z,2.).is_empty():
			_homes.append(p)
	_dives.resize(_homes.size())
	var quad := QuadMesh.new()
	quad.material = _material("fauna","fauna")
	_animals = _batch(quad,2*_homes.size()+2*int(_bear!=Vector3.ZERO),0.)
	for i in _homes.size():
		var p := _homes[i]
		var ground := Basis(Quaternion(Vector3.UP,World.normal_at(p.x,p.z)))
		var floor_basis := ground*Basis(Vector3.RIGHT,-PI*.5)*Basis.from_scale(Vector3(.53,.335,1.))
		_animals.set_instance_transform(_homes.size()+i,Transform3D(floor_basis,p+Vector3.UP*.026))
		_animals.set_instance_custom_data(_homes.size()+i,Color(4,0,0))
		_animal(i,p,1,0.)
	if _bear!=Vector3.ZERO:
		_animal(2*_homes.size(),_bear,3,0.)


func _animal(i: int, p: Vector3, tile: int, drop: float) -> void:
	var size := Vector3(1.89,1.29,1.) if tile>=2 else (Vector3(.43,.5,1.) if tile==0 else Vector3(.74,.26,1.))
	_animals.set_instance_transform(i,Transform3D(Basis.from_scale(size),p))
	_animals.set_instance_custom_data(i,Color(tile,drop,1. if i%2 else -1.,.85+.15*World.sun_at(p.x,p.z)))


func _process(dt: float) -> void:
	var cars := get_tree().get_nodes_in_group("vehicle")
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	for i in _homes.size():
		var p := _homes[i]
		if camera.global_position.distance_squared_to(p)>180.*180.:
			continue
		var distance := INF
		for car: Node3D in cars:
			distance = minf(distance,p.distance_to(car.global_position))
		_dives[i] = move_toward(_dives[i],1. if distance<Settings.DEOSAI_MARMOT_DIVE else 0.,dt*4.)
		if distance<7.:
			_dives[i] = 1.
		_animal(i,p,0 if distance<Settings.DEOSAI_MARMOT_ALERT and _dives[i]==0. else 1,_dives[i])
	if _bear==Vector3.ZERO:
		return
	var nearest := INF
	for car: Node3D in cars:
		nearest = minf(nearest,car.global_position.distance_to(_bear))
	_startle = move_toward(_startle,1. if nearest<95. else 0.,dt*.26)
	var p := _bear.lerp(_escape,_startle)
	p = World.ground(p.x,p.z)
	if nearest<41.:
		p.y -= 3.
	_animal(_homes.size()*2,p,2 if _startle>.0 else 3,0.)
	var plane := Basis(Quaternion(Vector3.UP,World.normal_at(p.x,p.z)))
	var base := plane*Basis(Vector3.RIGHT,-PI*.5)*Basis.from_scale(Vector3(2.46,1.43,1.))
	_animals.set_instance_transform(_homes.size()*2+1,Transform3D(base,p+Vector3.UP*.047))
	_animals.set_instance_custom_data(_homes.size()*2+1,Color(5,0,0))
