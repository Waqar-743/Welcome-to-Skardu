extends MultiMeshInstance3D
## One batch of soft, ground-following contact shadows. Static instances
## occupy the first slots. Traffic overwrites only the tail each frame.
const CAP := 192
var trees: Array[PackedFloat32Array]
var _fixed := 0
var _refresh := 0.
var _clumps := {}


func add_plant(p: Vector3, radius: float) -> void:
	var key := Vector2i((Vector2(p.x,p.z)/40.).floor())
	if not _clumps.has(key):
		_clumps[key] = []
	_clumps[key].append(Vector4(p.x,p.y,p.z,radius))


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mesh := PlaneMesh.new()
	mesh.subdivide_depth = 3
	mesh.subdivide_width = 3
	var arrays := mesh.get_mesh_arrays()
	var receiver := ArrayMesh.new()
	receiver.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = receiver
	multimesh.instance_count = CAP
	multimesh.visible_instance_count = 0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/contact.gdshader")
	mat.set_shader_parameter("heights", World.height_texture())
	mat.set_shader_parameter("fine", World.fine_texture())
	material_override = mat


func _put(slot: int, at: Vector3, yaw: float, size: Vector2, plant := false) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(size.x, 1., size.y))
	multimesh.set_instance_transform(slot, Transform3D(basis, at))
	multimesh.set_instance_custom_data(slot, Color(.021 if plant else .103, .39 if plant else .59, 0.))


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	var eye := cam.global_position
	_refresh -= delta
	if _refresh <= 0.:
		_refresh = .27
		# The instance slots are reused at arbitrary positions after a camera cut.
		custom_aabb = AABB(eye-Vector3.ONE*60.,Vector3.ONE*120.)
		_fixed = 0
		for rows in trees:
			for i in range(0, rows.size(), 16):
				if _fixed >= CAP - 24:
					break
				var p := Vector3(rows[i + 3], rows[i + 7], rows[i + 11])
				if p.distance_squared_to(eye) < 1764.:
					_put(_fixed, p, 0., Vector2(1.7, 1.7), true)
					_fixed += 1
		var cell := Vector2i((Vector2(eye.x,eye.z)/40.).floor())
		for offset: Vector2i in WorldView.AROUND:
			for plant: Vector4 in _clumps.get(cell + offset, []):
				if _fixed >= CAP-24:
					break
				var p := Vector3(plant.x,plant.y,plant.z)
				if p.distance_squared_to(eye) < 1600.:
					_put(_fixed,p,0.,Vector2(1.54,1.19)*plant.w,true)
					_fixed += 1
	var slot := _fixed
	for vehicle in get_tree().get_nodes_in_group("vehicle"):
		if slot < CAP and "half" in vehicle and vehicle.visible and vehicle.global_position.distance_squared_to(eye) < 1600.:
			_put(slot, vehicle.global_position, vehicle.rotation.y, vehicle.half * 1.55)
			slot += 1
	multimesh.visible_instance_count = slot
