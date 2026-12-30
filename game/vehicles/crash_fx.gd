extends MultiMeshInstance3D
## One world-space batch. Only write instances at birth.
const SPARKS := Settings.SPARK_COUNT
const PUFFS := Settings.SMOKE_COUNT
var car
var mat := ShaderMaterial.new()
var clock := 1.
var until := 0.
var due := 0.
var slot := 0
var warm := 3

func _ready() -> void:
	car = get_parent()
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.
	mat.shader = preload("crash_fx.gdshader")
	mat.set_shader_parameter("atlas",preload("smoke.webp"))
	mat.set_shader_parameter("spark",Vector2(Settings.SPARK_LIFE,Settings.SPARK_SIZE))
	mat.set_shader_parameter("puff",Vector4(Settings.SMOKE_LIFE,Settings.SMOKE_SIZE,Settings.SMOKE_LIFT,Settings.SMOKE_ALPHA))
	material_override = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = SPARKS+PUFFS
	car.damage.impact.connect(burst)
	car.damage.changed.connect(_changed)
	_changed()

func _changed() -> void:
	if car.damage.smoke>0.: return
	clock += maxf(Settings.SMOKE_LIFE,Settings.SPARK_LIFE)
	until = 0.
	due = 0.

func burst(_kind: int,_kmh: float,point: Vector3) -> void:
	var origin: Vector3 = car.global_transform*point
	var drift: Vector3 = car.linear_velocity*.35
	for i in SPARKS:
		var a := i*2.4
		var velocity := drift+Vector3(cos(a),sin(a*3.)*.6+.35,sin(a))*Settings.SPARK_THROW
		multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,origin))
		multimesh.set_instance_custom_data(i,Color(velocity.x,velocity.y,velocity.z,clock))
	until = clock+Settings.SPARK_LIFE

func _process(dt: float) -> void:
	clock += dt
	var smoke: float = car.damage.smoke
	visible = car.racing and (warm>0 or until>clock or smoke>0.)
	if not visible: return
	if warm>0:
		# Draw a puff over the bonnet behind the loading card.
		warm -= 1
		var bonnet: Vector3 = car.global_transform*Vector3(0,.65,-car.half.y)
		multimesh.set_instance_transform(SPARKS,Transform3D(Basis.IDENTITY,bonnet))
		multimesh.set_instance_custom_data(SPARKS,Color(0,1,0,-clock))
	if smoke>0. and clock>=due:
		var pos: Vector3 = car.global_transform*Vector3(-.35,.62,-car.half.y*.69)
		var wind: Vector3 = car.linear_velocity*.36
		multimesh.set_instance_transform(SPARKS+slot,Transform3D(Basis.IDENTITY,pos))
		multimesh.set_instance_custom_data(SPARKS+slot,Color(wind.x,smoke,wind.z,-clock))
		slot = (slot+1)%PUFFS
		due = clock+Settings.SMOKE_LIFE/PUFFS
	mat.set_shader_parameter("clock",clock)
