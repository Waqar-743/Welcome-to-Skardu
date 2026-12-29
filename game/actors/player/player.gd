extends CharacterBody3D

signal vehicle_changed(vehicle: Node3D)
signal prompt_changed(text: String)
var vehicle: Node3D
var input_enabled := true
var rider := preload("rider.gd").new()
var arm := SpringArm3D.new()
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -.21
var mode := 0
var manual := 0.0
var grace := 0.0
var buffer := 0.0
var loaded := false
var prompt := ""
@onready var world := get_node("/root/World")

func _ready() -> void:
	preload("../input_setup.gd").ensure()
	add_child(rider)
	reach.player = self
	add_child(reach)
	add_child(arm)
	arm.add_child(camera)
	arm.collision_mask = 3
	arm.margin = .15
	camera.far = 14000
	world.focus_ready.connect(_ground_ready)
	_focus()

func _ground_ready() -> void:
	loaded = true

func _focus() -> void:
	loaded = false
	world.set_focus(vehicle if vehicle else self)

func teleport(pos: Vector3, angle := 0.0) -> void:
	if vehicle: _leave()
	global_position = pos
	velocity = Vector3.ZERO
	yaw = angle
	rider.rotation = Vector3(0,yaw,0)
	arm.rotation = Vector3(pitch,yaw,0)
	reset_physics_interpolation()
	_focus()

func body_position() -> Vector3:
	return vehicle.global_position if vehicle else global_position

func speed_kmh() -> float:
	return vehicle.speed_kmh() if vehicle else velocity.length()*3.6

var reach := preload("interaction.gd").new()
var scan := 0.0

func mount(body: Node3D) -> void:
	vehicle = body
	velocity = Vector3.ZERO
	$Collision.disabled = true
	_focus()
	vehicle_changed.emit(vehicle)

func _leave() -> void:
	vehicle.park()
	vehicle = null
	$Collision.disabled = false
	rider.rotation = Vector3(0,yaw,0)
	vehicle_changed.emit(null)

func _exit_vehicle() -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = $Collision.shape
	query.collision_mask = 7
	var origin := vehicle.global_position
	# Driver's door first (right-hand drive), then the other sides, then further out: E must always let the player out.
	for i in 12:
		var dir: Vector3 = [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD][i%4]
		var p: Vector3 = origin+dir.rotated(Vector3.UP,vehicle.rotation.y)*((1.65 if dir.x else 2.95)+.9*(i/4))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.25,p+Vector3.DOWN*2,1))
		if hit.is_empty() or hit.normal.y < .7: continue
		p = hit.position+Vector3.UP*.16
		if p.y < world.height_at(p.x,p.z): continue
		query.transform = Transform3D(Basis.IDENTITY,p+$Collision.position)
		if space.intersect_shape(query,1).is_empty():
			teleport(p,yaw)
			return
	var road: Vector3 = world.nearest_road_point(origin).pos
	teleport(world.ground(road.x,road.z)+Vector3.UP*.2,yaw)

func _interaction() -> void:
	scan -= get_physics_process_delta_time()
	if scan <= 0:
		scan = .1
		var text := ""
		if vehicle:
			reach.clear()
			text = "Get out" if vehicle.four else "Get off"
		else:
			text = reach.find().get("text","")
		if text != prompt:
			prompt = text
			prompt_changed.emit(text)
	if Input.is_action_just_pressed("interact"):
		scan = 0
		if vehicle: _exit_vehicle()
		else: reach.use()

func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*.003
		pitch = clampf(pitch-event.relative.y*.003,-1.22,.89)
		manual = 1.6

func _camera(dt: float) -> void:
	manual -= dt
	if input_enabled:
		if Input.is_action_just_pressed("camera_toggle"): mode = (mode+1)%3
		for id in Input.get_connected_joypads():
			var look := Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y))
			if look.length()>.18:
				yaw -= look.x*dt*3
				pitch = clampf(pitch-look.y*dt*2,-1.22,.89)
				manual = 1.6
	if vehicle and manual<=0 and speed_kmh()>4:
		yaw = lerp_angle(yaw,vehicle.rotation.y,dt*3)
	var follow := 1. - exp(-24. * dt)
	arm.rotation = Vector3(lerp_angle(arm.rotation.x,pitch,follow),lerp_angle(arm.rotation.y,yaw,follow),0.)
	if not arm.shape:
		var probe := SphereShape3D.new()
		probe.radius = .115
		arm.shape = probe
	# Keep the pivot inside the capsule. The swept sphere protects the near plane.
	var shoulder := not vehicle and mode == 0
	var centre := Vector3.UP * (1.61 if mode == 2 else (1.44 if shoulder else 1.35))
	if shoulder:
		centre += arm.basis.x * .265
		if get_tree().get_meta("camera_bob",true):
			centre.y += rider.step_motion
	arm.position = arm.position.lerp(centre,1. - exp(-16. * dt)) if arm.position.y > .1 else centre
	arm.spring_length = [2.55,6.4,.01][mode] if not vehicle else [5.7,8.5,.01][mode]
	rider.visible = mode != 2
	camera.fov = lerpf(camera.fov,(62. if shoulder else 69.)+minf(speed_kmh()*.09,10),1. - exp(-5. * dt))

func _physics_process(dt: float) -> void:
	if input_enabled and loaded: _interaction()
	if vehicle:
		global_position = vehicle.model.to_global(vehicle.seat)
		rider.global_basis = vehicle.model.global_basis
		rider.pose(dt,0,false,true,vehicle.four)
	elif loaded:
		_walk(dt)
	_camera(dt)

func _walk(dt: float) -> void:
	if position.y < world.height_at(position.x,position.z)-3:
		teleport(world.ground(position.x,position.z)+Vector3.UP*.35,yaw)
		return
	var input := Input.get_vector("move_left","move_right","move_forward","move_back") if input_enabled else Vector2.ZERO
	var dir := Vector3(input.x,0,input.y).rotated(Vector3.UP,yaw)
	var heading := rider.rotation.y
	var angle := wrapf(atan2(-dir.x,-dir.z) - heading,-PI,PI) if dir.length_squared() > .0025 else 0.
	var planar := Vector2(velocity.x,velocity.z)
	var pace := planar.length()
	var turn_rate := lerpf(4.7,2.25,smoothstep(1.7,5.4,pace))
	if input_enabled:
		rider.rotation.y += clampf(angle,-dt * turn_rate,dt * turn_rate)
	var forward := -rider.basis.z
	var n := get_floor_normal() if is_on_floor() else Vector3.UP
	rider.grade = -n.dot(forward) / maxf(n.y,.5)
	var speed: float = rider.GAITS.walk[rider.SPEED]
	if Input.is_action_pressed("walk"):
		speed = rider.GAITS.stroll[rider.SPEED]
	elif Input.is_action_pressed("sprint") and dir.length_squared() > .01:
		rider.shift_time += dt
		speed = lerpf(rider.GAITS.jog[rider.SPEED],rider.GAITS.sprint[rider.SPEED],smoothstep(.85,2.3,rider.shift_time))
	else:
		rider.shift_time = 0.
	if rider.stair_time > 0.:
		speed = minf(speed,rider.GAITS.stairs[rider.SPEED])
	else:
		speed *= lerpf(1.,.85,smoothstep(.06,.34,absf(rider.grade)))
	match world.surface_at(position.x,position.z):
		&"water": speed *= .42
		&"sand": speed *= .72
	# Brake before a reversal. While pivoting, take short steps under the body.
	var target := Vector2(forward.x,forward.z) * speed * input.length() * smoothstep(-.15,.93,cos(angle))
	var braking := planar.dot(target - planar) < 0.
	var accel := (5.6 + .72 * pace) if braking else 4.2
	planar = planar.move_toward(target,dt * accel)
	velocity.x = planar.x
	velocity.z = planar.y
	grace = .12 if is_on_floor() else grace-dt
	buffer = .14 if input_enabled and Input.is_action_just_pressed("jump") else buffer-dt
	velocity.y -= dt*17
	if grace>0 and buffer>0:
		velocity.y = 5.8
		grace = 0
		buffer = 0
	elif is_on_floor() and input.length()>.1:
		_step(dir.normalized()*.18)
	elif is_on_wall():
		velocity += Vector3.DOWN.slide(get_wall_normal())*dt*10
	move_and_slide()
	rider.vertical = velocity.y
	var travel := get_position_delta()
	rider.pose(dt,Vector2(travel.x,travel.z).length()/dt,not is_on_floor(),false,false)

func _step(motion: Vector3) -> void:
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform,motion,hit) or hit.get_normal().y>.66: return
	var lift := Vector3.UP*.39
	if test_move(global_transform,lift) or test_move(global_transform.translated(lift),motion): return
	if test_move(global_transform.translated(lift+motion),-lift,hit) and hit.get_normal().y>.68:
		var rise := lift.y + hit.get_travel().y
		if rise > .035:
			rider.stair_time = .38
			position.y += rise


func set_mouth(amount: float) -> void:
	rider.set_mouth(amount)

