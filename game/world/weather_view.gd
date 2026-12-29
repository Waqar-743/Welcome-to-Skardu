extends MultiMeshInstance3D
## Fixed world lattice, wrapped around the eye in the vertex shader.
func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/precipitation.gdshader")
	mat.set_shader_parameter("ground", World.fine_texture())
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -24, Vector3.ONE * 48)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = 9000
	var rng := RandomNumberGenerator.new()
	rng.seed = 115
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(),rng.randf(),rng.randf()) * 26))

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position
	var count := 9000 if Weather.wetness > .0 else 5800
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
	visible = Weather.mode != &"clear" or Engine.get_process_frames() < 5
