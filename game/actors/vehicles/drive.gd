extends RigidBody3D

@export var jeep := false
var street_id := ""             ## sedan, suv or van: an ordinary car taken from the street
var four: bool:                 ## has four wheels
	get: return jeep or street_id != ""
var half: Vector2:              ## half width and length, for reach
	get: return half_of(street_id if street_id != "" else ("jeep" if jeep else "bike_still"))
var display_name: String:
	get: return {sedan = "car", suv = "SUV", van = "van"}.get(street_id, "Mountain 4x4" if jeep else "125 cc motorcycle")
var driver: CharacterBody3D
var model := preload("car_body.gd").new()
var points: Array[Vector3]
var spin := 0.0
var loaded := false
var parked := false
var seat: Vector3:
	get:
		if street_id != "": return SEATS[street_id]
		return Vector3(.4,.105,.18) if jeep else Vector3(0,-.015,.17)
## Driver's seat per street car, right-hand drive. See docs/SEATS.md.
const SEATS := {sedan = Vector3(.36,-.36,.12), suv = Vector3(.4,-.2,.12), van = Vector3(.4,-.12,-.55)}
@onready var world := get_node("/root/World")

static func half_of(id: String) -> Vector2:
	return {bike_still = Vector2(.34,1.), jeep = Vector2(.97,2.04), suv = Vector2(.94,2.31)}.get(id, Vector2(.84,2.04))

func _ready() -> void:
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.UP*.48
	axis_lock_angular_x = not four
	axis_lock_angular_z = not four
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0
	angular_damp = 2
	for z in [-1,1]:
		if street_id == "suv":
			for x in [-1,1]:
				points.append(Vector3(x*.825,.346,z*1.394))
		elif street_id != "":
			for x in [-1,1]:
				points.append(Vector3(x*.732,.31,z*1.23))
		elif jeep:
			for x in [-1,1]:
				points.append(Vector3(x*.814,.39,z*1.212))
		else:
			points.append(Vector3(0,.32,z*.68))
	add_child(model)
	if street_id != "": model.build_car(street_id,points,1.116 if street_id == "suv" else 1.0)
	else: model.build(jeep,points)
	world.focus_ready.connect(_ready_ground)

func _ready_ground() -> void:
	loaded = true

func interact_prompt() -> String:
	return ("Drive " if four else "Ride ") + display_name

func interact(player: CharacterBody3D) -> void:
	if not driver and not player.vehicle:
		driver = player
		parked = false
		loaded = false
		player.mount(self)

func speed_kmh() -> float:
	return linear_velocity.length()*3.6

func park() -> void:
	driver = null
	parked = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

func reset_upright() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	rotation = Vector3(0,rotation.y,0)
	position.y = world.height_at(position.x,position.z)+.58
	reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	var idle: bool = parked or not loaded or (not driver and (not world.focus or global_position.distance_squared_to(world.focus.global_position)>6400))
	model.rest(driver == null and (idle or freeze))
	if idle and driver == null and freeze and not model.lamp.visible and not model.brake.visible and not model.dust.emitting:
		return
	var active: bool = driver != null and driver.input_enabled
	var surface: StringName = world.surface_at(position.x,position.z)
	var brake := not active or Input.is_action_pressed("brake")
	model.effects(surface,driver != null and (world.time_of_day<6 or world.time_of_day>18.5),brake and driver != null,not freeze and speed_kmh()>12)
	if idle:
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		return
	if (active and Input.is_action_just_pressed("reset_vehicle")) or position.y < world.height_at(position.x,position.z)-3:
		reset_upright()
		return
	var space := get_world_3d().direct_space_state
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(position+Vector3.UP,position+Vector3.DOWN*100,1))
	freeze = ground.is_empty()
	if freeze: return
	var throttle := Input.get_axis("move_back","move_forward") if active else 0.0
	var steering := Input.get_axis("move_right","move_left") if active else 0.0
	var forward := -global_basis.z
	var speed := linear_velocity.dot(forward)
	var gravel := surface == &"gravel"
	var limit := 27.8 if four else 26.4
	match surface:
		&"road": pass
		&"sand": limit = 19 if jeep else (13 if four else 11)
		&"water": limit = 6
		&"dirt_road": limit *= .88
		_: limit *= .79
	var contacts := 0
	var normal := Vector3.ZERO
	for i in points.size():
		var arm := global_basis*points[i]
		var start := position+arm+Vector3.UP*.45
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+Vector3.DOWN*1.12,3))
		var wheel := model.wheels[i]
		if i == 0: spin = wrapf(spin-speed*dt/points[i].y,-PI,PI)
		wheel.basis = Basis(Vector3.UP,steering*.42 if points[i].z < 0 else 0.0) * Basis(Vector3.RIGHT,spin)
		if wheel.has_meta("scale"): wheel.basis = wheel.basis.scaled_local(Vector3.ONE*float(wheel.get_meta("scale")))
		if hit.is_empty(): continue
		var compression: float = hit.position.y-position.y
		if four: compression -= arm.y-points[i].y
		wheel.position.y = points[i].y+clampf(compression+(.0 if four else arm.z*sin(model.rotation.x)),-.22,.21)
		if compression < -.21: continue
		contacts += 1
		normal += hit.normal
		var v := linear_velocity+angular_velocity.cross(arm-global_basis*center_of_mass)
		var spring := clampf(9.81+compression*155-v.dot(hit.normal)*17,0,65)
		apply_force(Vector3.UP*spring*mass/points.size(),arm)
	if contacts == 0: return
	if not driver and contacts == points.size() and linear_velocity.length()<.14 and angular_velocity.length()<.14 and position.y-ground.position.y<.04:
		park()
		return
	normal = normal.normalized()
	var tangent := forward.slide(normal).normalized()
	var side := tangent.cross(normal)
	var yaw := steering*clampf(speed*.32,-1,1)*1.31/(1+absf(speed)*.031)
	angular_velocity.y = move_toward(angular_velocity.y,yaw,dt*5)
	if not four:
		model.rotation.z = lerpf(model.rotation.z,yaw*absf(speed)*.036,dt*6)
		model.rotation.x = lerpf(model.rotation.x,asin(tangent.y),dt*9)
	var target := throttle*limit if throttle>=0 else throttle*6
	var power := 5.3 if four else 5.9
	if brake:
		target = 0
		power = 12
	elif is_zero_approx(throttle):
		power = 1.6
	var grip := 3.1 if gravel else 9.0
	if brake and active: grip *= .4
	var drive := clampf((target-linear_velocity.dot(tangent))*2,-power,power)
	apply_central_force(mass*(tangent*drive-side*linear_velocity.dot(side)*grip))
