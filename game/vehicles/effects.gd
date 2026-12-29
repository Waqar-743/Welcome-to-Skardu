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
	var dirt := StandardMaterial3D.new()
	dirt.vertex_color_use_as_albedo = true
	dirt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip.material_override = dirt
	add_child(strip)
	var plume := MultiMeshInstance3D.new()
	clouds.transform_format = MultiMesh.TRANSFORM_3D
	clouds.use_custom_data = true
	clouds.mesh = QuadMesh.new()
	clouds.instance_count = 96
	clouds.visible_instance_count = 0
	plume.multimesh = clouds
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.extra_cull_margin = 6
	aerosol.shader = preload("res://vehicles/dust.gdshader")
	plume.material_override = aerosol
	add_child(plume)

func _process(dt: float) -> void:
	elapsed += dt
	aerosol.set_shader_parameter("clock",elapsed)
	aerosol.set_shader_parameter("rain",Weather.wetness)
	aerosol.set_shader_parameter("powder",Vector3(.62,.49,.31) if Weather.mode==&"clear" else (Vector3(.88,.93,1.) if Weather.snow>0 else Vector3(.35,.39,.44)))
	var speed: float = car.speed_kmh()
	var intensity: float = minf(speed/70.,1.)*(.72+car.slip*.55)
	var contact := PackedVector3Array()
	if warm>0:
		# Submit both materials during the race loading screen.
		marks.clear_surfaces()
		marks.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for offset in [Vector3.ZERO,Vector3.RIGHT*.1,Vector3.BACK*.1]:
			marks.surface_set_color(Color.TRANSPARENT)
			marks.surface_add_vertex(car.global_position+offset)
		marks.surface_end()
		warm -= 1
	for i in 2:

		var at: Vector3 = car.global_transform*car.wheels[2+i]
		at.y = World.height_at(at.x,at.z)+.034
		var distance := previous[i].distance_to(at)
		if distance>.54 or warm>0:
			var steps := clampi(ceili(distance/.65),1,6) if distance<6 else 1
			if warm>0 or (car.on_ground and speed>6):
				for j in steps:
					var point := previous[i].lerp(at,float(j+1)/steps)
					var velocity: Vector3 = car.basis.z*1.3+car.basis.x*((i*2-1)*(.8+car.slip*2.)+sin(elapsed*75.)*.41)
					clouds.set_instance_transform(cursor,Transform3D(Basis.IDENTITY,point))
					clouds.set_instance_custom_data(cursor,Color(elapsed,intensity,velocity.x,velocity.z))
					cursor = (cursor+1)%96
					clouds.visible_instance_count = mini(96,clouds.visible_instance_count+1)
			previous[i] = at
		for side in [-1,1]:
			var point: Vector3 = at+car.basis.x*.124*side
			point.y = World.height_at(point.x,point.z)+.034
			contact.append(point)
	if prev.distance_squared_to(car.position)<.46: return
	if prev.distance_squared_to(car.position)>9 or not car.on_ground:
		history.clear()
	prev = car.position
	if not car.on_ground: return
	history.append_array(contact)
	if history.size()>256: history = history.slice(4)
	if history.size()<8: return
	marks.clear_surfaces()
	for i in 2:
		marks.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in range(i*2,history.size(),4):
			marks.surface_set_color(Color(.19,.135,.092,.38*minf(1,j/80.)))
			marks.surface_add_vertex(history[j])
			marks.surface_add_vertex(history[j+1])
		marks.surface_end()
