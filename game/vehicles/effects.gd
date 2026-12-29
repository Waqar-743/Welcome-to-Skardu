extends Node3D

var car
var clouds := MultiMesh.new()
var aerosol := ShaderMaterial.new()
var elapsed := 0.
var cursor := 0
var previous := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
var marks := ImmediateMesh.new()
var history := PackedVector3Array()
var prev := Vector3.ZERO
var warm := 3
var metres := 0.
var samples := PackedFloat32Array()
var ghost := false
var last_pose := Vector3.ZERO


func _ready() -> void:
	car = get_parent()
	top_level = true
	global_transform = Transform3D.IDENTITY
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	var strip := MeshInstance3D.new()
	strip.mesh = marks
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost = not car is RigidBody3D
	var dirt := ShaderMaterial.new()
	dirt.shader = preload("res://vehicles/ruts.gdshader")
	strip.material_override = dirt
	add_child(strip)
	var plume := MultiMeshInstance3D.new()
	clouds.transform_format = MultiMesh.TRANSFORM_3D
	clouds.use_custom_data = true
	clouds.mesh = QuadMesh.new()
	clouds.instance_count = 112
	clouds.visible_instance_count = 0
	plume.multimesh = clouds
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.extra_cull_margin = 10
	plume.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	aerosol.shader = preload("res://vehicles/dust.gdshader")
	aerosol.set_shader_parameter("grain",load("res://vehicles/wear.jpg"))
	plume.material_override = aerosol
	add_child(plume)

func _process(dt: float) -> void:
	elapsed += dt
	aerosol.set_shader_parameter("clock",elapsed)
	aerosol.set_shader_parameter("rain",Weather.wetness)
	var spray: bool = not ghost and car.wading
	aerosol.set_shader_parameter("powder",Vector3(.86,.91,.93) if spray else (Vector3(.785,.667,.525) if Weather.mode==&"clear" else (Vector3(.799,.796,.785) if Weather.snow>0 else Vector3(.64,.694,.734))))
	var movement: Vector3 = car.global_position-last_pose
	var speed: float = movement.length()/maxf(dt,.001)*3.6 if ghost else car.speed_kmh()
	var slide: float = absf(car.basis.x.dot(movement.normalized())) if ghost else car.slip
	var grounded: bool = car.position.y-World.height_at(car.position.x,car.position.z)<.93 if ghost else car.on_ground and not car.wading
	var teleport := movement.length_squared()>64.
	last_pose = car.global_position
	var intensity := minf(speed/76.,1.)*(.82+slide*.64)
	if teleport or (ghost and not car.is_visible_in_tree()):
		cursor=0
		clouds.visible_instance_count=0
		history.clear()
		samples.clear()
		marks.clear_surfaces()
		warm=3
		if ghost and not car.is_visible_in_tree(): return
	var contact := PackedVector3Array()
	for i in 2:
		var side := i*2-1
		var rear := Vector3(side*car.model.width,-.64,car.model.axle)
		var at: Vector3 = car.global_transform*rear
		at.y = (World.water_y(at.x,at.z) if spray else World.height_at(at.x,at.z))+.043
		var distance := previous[i].distance_to(at)
		if distance>.48 or warm>0:
			var steps := clampi(ceili(distance/.64),1,9) if distance<8 else 1
			if warm>0 or ((grounded or spray) and speed>6):
				for j in steps:
					var f := float(j+1)/steps
					var point := previous[i].lerp(at,f)
					var velocity: Vector3 = car.basis.z*1.64+car.basis.x*(side*(.72+slide*1.7)+sin(elapsed*75.)*.47)
					clouds.set_instance_transform(cursor,Transform3D(Basis.IDENTITY,point))
					clouds.set_instance_custom_data(cursor,Color(elapsed-dt*(1.-f),0. if teleport else intensity,velocity.x,velocity.z))
					cursor = (cursor+1)%clouds.instance_count
					clouds.visible_instance_count = mini(clouds.instance_count,clouds.visible_instance_count+1)
			previous[i] = at
		if ghost: continue
		for edge in [-1,1]:
			var point: Vector3 = at+car.basis.x*.117*edge
			point.y = World.height_at(point.x,point.z)+.022
			contact.append(point)
	if warm>0:
		warm-=1
		if not ghost:
			marks.clear_surfaces()
			marks.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for offset in [Vector3.ZERO,Vector3.RIGHT*.1,Vector3.BACK*.1]:
				marks.surface_set_uv(Vector2.ZERO)
				marks.surface_set_color(Color.TRANSPARENT)
				marks.surface_add_vertex(car.global_position+offset)
			marks.surface_end()
	if ghost: return
	var distance := prev.distance_to(car.position)
	if distance<.48: return
	if distance>8 or not grounded:
		metres=0.
		history.clear()
		samples.clear()
	prev = car.position
	if not grounded: return
	metres+=distance
	history.append_array(contact)
	samples.append(metres)
	if samples.size()>62:
		history=history.slice(4)
		samples=samples.slice(1)
	if samples.size()<3: return
	# Two tyre tracks in one strip. Degenerate triangles bridge the gap.
	marks.clear_surfaces()
	marks.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 2:
		if i==1:
			marks.surface_add_vertex(history[history.size()-3])
			marks.surface_add_vertex(history[2])
		for j in samples.size():
			var alpha := smoothstep(0.,1.5,samples[j]-samples[0])*smoothstep(0.,1.5,metres-samples[j])
			marks.surface_set_color(Color(1.,1.,1.,alpha))
			for edge in 2:
				marks.surface_set_uv(Vector2(edge*2.-1.,samples[j]))
				marks.surface_add_vertex(history[j*4+i*2+edge])
	marks.surface_end()
