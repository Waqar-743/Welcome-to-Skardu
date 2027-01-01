extends MultiMeshInstance3D
## Fixed world lattice, wrapped around the eye in the vertex shader.
var blown := MultiMeshInstance3D.new()
var warm := 5
var wind_time := 0.
var wind_mat := ShaderMaterial.new()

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
	_setup_wind()

func _setup_wind() -> void:
	var mat := wind_mat
	mat.shader = preload("res://world/blown_sand.gdshader")
	mat.set_shader_parameter("ground",World.fine_texture())
	mat.set_shader_parameter("river",Track.mask_texture())
	mat.set_shader_parameter("detail",load(World.data_path("detail.png")))
	mat.set_shader_parameter("wind",Settings.BLOWN_WIND.normalized())
	mat.set_shader_parameter("reach",Settings.BLOWN_RANGE)
	mat.set_shader_parameter("stream",Vector4(Settings.BLOWN_LENGTH,Settings.BLOWN_WIDTH,Settings.BLOWN_HEIGHT,Settings.BLOWN_TILT))
	mat.set_shader_parameter("curl",Settings.BLOWN_CURL)
	mat.set_shader_parameter("drift",Settings.BLOWN_FLOW)
	mat.set_shader_parameter("opacity",Vector3(Settings.BLOWN_ALPHA,Settings.BLOWN_SNOW,Settings.BLOWN_GRAIN_ALPHA))
	mat.set_shader_parameter("crest_gain",Settings.BLOWN_CREST)
	mat.set_shader_parameter("backlight",Settings.BLOWN_BACKLIGHT)
	for node in get_parent().get_children():
		if node is GameSky:
			node.night_changed.connect(_sunlight.bind(node.sun))
			_sunlight(0.,node.sun)
			break
	mat.set_shader_parameter("grains",Vector3(Settings.BLOWN_GRAIN_SIZE,Settings.BLOWN_GRAIN_RANGE,Settings.BLOWN_GRAIN_HEIGHT))
	mat.set_shader_parameter("limits",Vector3(Settings.BLOWN_NEAR,Settings.BLOWN_FULL,Settings.BLOWN_MIN_PIXELS))
	var sheet := QuadMesh.new()
	sheet.subdivide_width=5
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=sheet
	var rows := Settings.BLOWN_ROWS
	var count := rows*rows
	batch.instance_count=count+Settings.BLOWN_GRAINS
	var rng := RandomNumberGenerator.new()
	rng.seed=438
	for i: int in batch.instance_count:
		var jitter := Vector2(rng.randf(),rng.randf())
		var speed := 0. # Grains use zero in the speed channel.
		if i<count:
			# Neighbours in a row overlap and travel together. Internal
			# streaks and opacity still move independently on each patch.
			var row := floorf(float(i)/rows)
			var col := i%rows
			var offset := Vector2(fmod(i*.618,1.)*.2-.1,fmod(i*.414,1.)*.22+.39)
			offset.x+=fmod(row*.382,1.)-(col%3-1)*Settings.BLOWN_OVERLAP
			jitter=(Vector2(col,row)+offset)/rows
			speed=.89+.22*fmod(row*.618+.19,1.)
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		var phase := fmod(i*.75488+.31,1.) if i<count else rng.randf()
		batch.set_instance_custom_data(i,Color(jitter.x,jitter.y,phase,speed))
	blown.multimesh=batch
	blown.material_override=mat
	blown.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blown.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var radius := Settings.BLOWN_RANGE+Settings.BLOWN_LENGTH
	blown.custom_aabb=AABB(-Vector3.ONE*radius,Vector3.ONE*radius*2.)
	add_child(blown)

func _sunlight(night: float,sun: DirectionalLight3D) -> void:
	wind_mat.set_shader_parameter("sun_dir",sun.global_basis.z*(1.-night))

func _process(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	global_position = camera.global_position
	if warm>0: warm-=1
	var count := 9000 if Weather.wetness > .0 else 5800
	# Keep the parent visible in clear weather so the wind can still draw.
	if warm==0 and Weather.mode==&"clear": count=0
	if multimesh.visible_instance_count != count:
		multimesh.visible_instance_count = count
	blown.visible = not World.deosai and (warm>0 or Weather.wetness==0.)
	if blown.visible:
		# Force-drawn review frames have no render delta. Use simulation time.
		wind_time+=dt
		var wave := wind_time*Settings.BLOWN_GUST
		# High cameras see more of a flat patch. Scale both axes together.
		var eye := camera.global_position
		var height := eye.y-World.height_at(eye.x,eye.z)
		var scale_factor := sqrt(minf(1.,Settings.BLOWN_EYE/maxf(.1,height)))
		wind_mat.set_shader_parameter("gust",Vector4(wind_time*Settings.BLOWN_SPEED,wave,sin(wave),scale_factor))
