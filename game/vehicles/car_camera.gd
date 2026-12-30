class_name CarCamera extends Camera3D

const BONNET := Vector3(0,.99,-.82)
## Between the seats and behind the driver, looking past the the hair and shoulder at the road.
const ONBOARD := Transform3D(Basis(Vector3(.9945,0,.1045),Vector3(.0163,.9877,-.1556),Vector3(-.1032,.1564,.9823)),Vector3(-.05,1.03,.80))
const ONBOARD_FOV := 62.
var target: Node3D
var mode := 0
var heading := Vector3.ZERO
var time := 0.
var shake_enabled := true
var orbit_frame := -1

func _ready() -> void:
	preload("controls.gd").ensure()
	# The target is sampled at render time. A second interpolation here
	# would delay the eye by another frame relative to the dashboard.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50
	near = .035
	far = 40000

func next_mode() -> void:
	mode = (mode+1)%5
	heading = Vector3.ZERO

func orbit(t: float) -> void:
	if not is_instance_valid(target): return
	orbit_frame = Engine.get_process_frames()
	var p := target.global_position
	global_position = p+Vector3(sin(t)*5.5,1.15,cos(t)*5.5)
	global_position.y = maxf(global_position.y,World.height_at(global_position.x,global_position.z)+.5)
	look_at(p+Vector3.UP*.25)

func _process(dt: float) -> void:
	if not is_instance_valid(target) or not current or Engine.get_process_frames()==orbit_frame: return
	if Input.is_action_just_pressed("camera_next"): next_mode()
	var t := target.get_global_transform_interpolated()
	var v := (target as RigidBody3D).linear_velocity.length() if target is RigidBody3D else 0.
	var back := Input.is_action_pressed("look_back")
	if "model" in target and is_instance_valid(target.model.driver):
		var inside := mode==2 and not back
		target.model.driver.visible = not inside
		var dashboard: Mesh = target.model.interior if inside or (mode==4 and not back) else target.model.exterior
		if target.model.cabin.mesh!=dashboard: target.model.cabin.mesh=dashboard
	fov = (75 if mode==2 else 62)+minf(10,v*.32)
	if mode==4 and not back:
		fov = ONBOARD_FOV+minf(6,v*.2)
		global_transform = t*ONBOARD
		return
	if mode>=2 and not back:
		global_transform = t.translated_local(Vector3(.39,.844,.355) if mode==2 else BONNET)
		rotate_object_local(Vector3.RIGHT,-.22 if mode==2 else -.105)
		return
	var dir := t.basis.z
	dir.y = 0
	dir = dir.normalized()
	heading = dir if heading.is_zero_approx() else heading.lerp(dir,1-exp(-dt*8)).normalized()
	var d := heading*(-1 if back else 1)
	var p := t.origin
	time += dt
	var y := 2.15 if mode==0 else 3.8
	var shake := 0.
	if shake_enabled and "roughness" in target: shake = sin(time*53)*minf(.04,target.roughness*.14)
	var wanted := p+d*(6.4 if mode==0 else 9.5)+Vector3.UP*(y+shake)
	for f: float in [.4,.7,1.]:
		var point := p.lerp(wanted,f)
		wanted.y += maxf(0,World.height_at(point.x,point.z)+.48-point.y)/f
	wanted.y = maxf(wanted.y,World.water_y(wanted.x,wanted.z)+.9)
	global_position = wanted
	look_at(p-d*3.7+Vector3.UP*.31)
