class_name CarCamera extends Camera3D

const CHASE_FOV := 62.
var dolly_from := Vector3.ZERO
var dolly_end := Transform3D.IDENTITY
var dolly_aim := Vector3.ZERO

const BONNET := Vector3(0,.99,-.82)
## Between the seats and behind the driver, looking past the the hair and shoulder at the road.
const ONBOARD := Transform3D(Basis(Vector3(.9945,0,.1045),Vector3(.0163,.9877,-.1556),Vector3(-.1032,.1564,.9823)),Vector3(-.05,1.03,.80))
const ONBOARD_FOV := 62.
var target: Node3D:
	set(value):
		if is_instance_valid(target) and target.has_signal("landed") and target.is_connected("landed",_landed):
			target.disconnect("landed",_landed)
		target = value
		if is_instance_valid(value) and value.has_signal("landed"):
			value.connect("landed",_landed)
		heading = Vector3.ZERO
		impact = 0.
var mode := 0
var heading := Vector3.ZERO
var time := 0.
var impact := 0.
var float_height := 0.
var landing := false
var age := 0.
var shake_enabled := true:
	set(value):
		shake_enabled = value
		if not value: impact = 0.
var orbit_frame := -1

func _ready() -> void:
	preload("controls.gd").ensure()
	# The target is sampled at render time. A second interpolation here
	# would delay the eye by another frame relative to the dashboard.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50
	near = .035
	far = 40000

func shake(strength: float) -> void:
	if not shake_enabled or strength<=0.: return
	landing = false
	impact = maxf(impact*(1.-age/Settings.CAM_DRIVE_DURATION),minf(1.,strength*Settings.CAM_DRIVE_IMPACT))
	age = 0.

func _landed(strength: float) -> void:
	shake(strength)
	landing = true

func next_mode() -> void:
	mode = (mode+1)%5
	heading = Vector3.ZERO

## The crash card covers half the picture: show the whole car behind it, never the cabin.
func outside() -> void:
	if not is_instance_valid(target): return
	mode = 0
	impact = 0.
	heading = Vector3.ZERO
	_process(0.)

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
	var velocity := (target as RigidBody3D).linear_velocity if target is RigidBody3D else Vector3.ZERO
	var v := velocity.length()
	time += dt
	age = minf(age+dt,Settings.CAM_DRIVE_DURATION)
	var envelope := 1.-age/Settings.CAM_DRIVE_DURATION
	var kick := impact*envelope*envelope*Settings.CAM_DRIVE_SHAKE*sin(age*Settings.CAM_DRIVE_FREQ)
	var back := Input.is_action_pressed("look_back")
	if "model" in target and is_instance_valid(target.model) and is_instance_valid(target.model.driver):
		var inside := mode==2 and not back
		target.model.driver.visible = not inside
		var dashboard: Mesh = target.model.interior if inside or (mode==4 and not back) else target.model.exterior
		if target.model.cabin.mesh!=dashboard: target.model.cabin.mesh=dashboard
	fov = (75 if mode==2 else CHASE_FOV)+minf(Settings.CAM_DRIVE_WIDE,v*Settings.CAM_DRIVE_SPEED)
	if mode==4 and not back:
		fov = ONBOARD_FOV+minf(Settings.CAM_DRIVE_ONBOARD,v*Settings.CAM_DRIVE_ONBOARD_SPEED)
		global_transform = (t*ONBOARD).translated_local(Vector3.UP*kick*Settings.CAM_DRIVE_CABIN)
		return
	if mode>=2 and not back:
		var seat := Vector3(.39,.844,.355) if mode==2 else BONNET
		global_transform = t.translated_local(seat+Vector3.UP*kick*Settings.CAM_DRIVE_CABIN)
		rotate_object_local(Vector3.RIGHT,-.22 if mode==2 else -.105)
		return
	var dir := t.basis.z
	dir.y = 0
	if dir.is_zero_approx(): dir = Vector3.BACK if heading.is_zero_approx() else heading
	dir = dir.normalized()
	# Blend only the lateral component so reversing never flips the camera.
	var right := Vector3(dir.z,0.,-dir.x)
	var weight := Settings.CAM_DRIVE_SLIDE*smoothstep(Settings.CAM_DRIVE_SLOW,Settings.CAM_DRIVE_FAST,v)
	if heading.is_zero_approx(): float_height = 0.
	if not back: dir = (dir-right*velocity.normalized().dot(right)*weight).normalized()
	heading = dir if heading.is_zero_approx() else heading.lerp(dir,1-exp(-dt*Settings.CAM_DRIVE_LAG)).normalized()
	var d := heading*(-1 if back else 1)
	var p := t.origin
	var y := 2.15 if mode==0 else 3.8
	var bump := 0.
	var rush := smoothstep(Settings.CAM_DRIVE_HIGH,Settings.DRIVE_CRUISE,v)
	if shake_enabled and "roughness" in target:
		var ripple: float = Settings.CAM_DRIVE_VIBRATE+target.roughness*Settings.CAM_DRIVE_ROAD
		bump = rush*sin(time*Settings.CAM_DRIVE_RIPPLE)*minf(Settings.CAM_DRIVE_CAP,ripple)
	var lift := 0.
	if shake_enabled and target is RallyCar:
		lift = Settings.CAM_DRIVE_FLOAT*smoothstep(0.,Settings.SPRING_AIR,(target as RallyCar).air)
	if dt<=0. or not shake_enabled: float_height = 0.
	float_height = lerpf(float_height,lift,1.-exp(-dt*Settings.CAM_DRIVE_SPRING))
	# Single compression and release, sampled continuously even at 20 fps.
	if landing: kick = -impact*Settings.CAM_DRIVE_DIP*sin(PI*envelope)*envelope
	global_transform = chase_pose(p,d,mode!=0,y+bump+float_height+kick,Settings.CAM_DRIVE_PULL*smoothstep(0.,Settings.DRIVE_CRUISE,v))

func chase_pose(p: Vector3,d: Vector3,far_view := false,rise := 2.15,pull := 0.) -> Transform3D:
	var wanted := p+d*((9.5 if far_view else 6.4)+pull)+Vector3.UP*rise
	for f: float in [.4,.7,1.]:
		var point := p.lerp(wanted,f)
		wanted.y += maxf(0,World.height_at(point.x,point.z)+.48-point.y)/f
	wanted.y = maxf(wanted.y,World.water_y(wanted.x,wanted.z)+.9)
	return Transform3D(Basis.looking_at(p-d*3.7+Vector3.UP*.31-wanted),wanted)

# The eye follows one straight segment. Check the entire segment in each
# car's local frame against a padded box including bumpers and spare wheel.
func clear_segment(a: Vector3,b: Vector3,grid: Array) -> bool:
	for c: RallyCar in grid:
		var h := c.half
		var box := AABB(Vector3(-h.x,-.64,-h.y),Vector3(h.x*2.,2.,h.y*2.)).grow(.48)
		if box.intersects_segment(c.to_local(a),c.to_local(b))!=null: return false
	return true

func prepare_dolly(grid: Array,side: float) -> void:
	mode = 0
	impact = 0.
	heading = target.global_basis.z.slide(Vector3.UP).normalized()
	var right := Vector3(heading.z,0.,-heading.x)
	var p := target.global_position
	dolly_end = chase_pose(p,heading)
	dolly_aim = p+Vector3.UP*.25
	dolly_from = p+right*side*Settings.DOLLY_SIDE+heading*Settings.DOLLY_BACK+Vector3.UP*Settings.DOLLY_RISE
	if not clear_segment(dolly_from,dolly_end.origin,grid):
		dolly_from.y = dolly_end.origin.y
		if not clear_segment(dolly_from,dolly_end.origin,grid): dolly_from = dolly_end.origin
	dolly(0.)

func dolly(fraction: float) -> void:
	orbit_frame = Engine.get_process_frames()
	var t := smoothstep(0.,1.,fraction)
	if t>=1.:
		global_transform = dolly_end
		fov = CHASE_FOV
		return
	var eye := dolly_from.lerp(dolly_end.origin,t)
	eye.y = maxf(eye.y,World.height_at(eye.x,eye.z)+.6)
	var look := target.global_position-heading*3.7+Vector3.UP*.31
	look_at_from_position(eye,dolly_aim.lerp(look,t))
	fov = lerpf(Settings.DOLLY_FOV,CHASE_FOV,t)
