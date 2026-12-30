class_name RallyCar extends RigidBody3D

signal gear_changed(gear: int)
signal landed(strength: float)
signal hit(strength: float)

const DATA := [
	["jeep","Kesar 17","Open jeep","Short wheelbase, quick turn-in and strong low gears.","b48347",147,102,1460,121,.78,1.18,2.0],
	["wagon","Shigar 42","Station wagon","Heavy and planted across the fast plain.","d8ccb0",196,100,2080,124,.82,1.43,2.39],
	["pickup","Braldu 63","Double cab","Long travel and a lively unladen rear axle.","496978",181,96,1850,125,.81,1.54,2.58],
	["compact","Kacho 28","Three-door","A light, narrow truck for the tight sections.","7c886a",99,99,1080,115,.69,1.08,1.77]]
const Splash := preload("splash.gd")
const RATIOS := [0.,3.8,2.42,1.73,1.32,1.04]
var controls_enabled := false
var autopilot := false
var manual := false
var rpm := 950.
var redline := 5600.
var gear := 1
var throttle := 0.
var brake_amount := 0.
var steer := 0.
var on_ground := false
var slip := 0.
var half := Vector2(.94,2.)
var id: StringName = &"jeep"
var spec: Array = DATA[0]
var model := preload("model.gd").new()
var splash := Splash.new()
var travel := PackedFloat32Array([0,0,0,0])
var wheels := PackedVector3Array()
var spin := 0.
var sand := 0.
var s := 0.
var hand := false
var wading := false
var clutch := 0.
var shift_timer := 0.
var air := 0.
var roughness := 0.
var hold := false
var rest_pose: Transform3D
var wheel_speed := PackedFloat32Array([0,0,0,0])
var previous_speed := Vector3.ZERO
var steer_angle := .55

static func list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for a: Array in DATA:
		result.append({id=StringName(a[0]),name=a[1],kind=a[2],description=a[3],color=Color(a[4]),stats={power=a[5],grip=a[6],weight=a[7],top_speed=a[8]}})
	return result

func setup(key: StringName) -> void:
	for a: Array in DATA:
		if key == a[0]:
			id = key
			spec = a
	half = Vector2(float(spec[9])+.16,spec[11])
	mass = spec[7]
	wheels.clear()
	for z in [-1,1]:
		for x in [-1,1]:
			wheels.append(Vector3(x*spec[9],-.64,z*spec[10]))

func _ready() -> void:
	preload("controls.gd").ensure()
	if wheels.is_empty(): setup(id)
	can_sleep = false
	collision_layer = 4
	collision_mask = 2
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0
	angular_damp = .35
	inertia = mass*Vector3(half.y*.88,half.y*.83,.57)
	var box := BoxShape3D.new()
	box.size = Vector3(half.x*1.85,1.28,half.y*1.94)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position.y = .37
	add_child(collider)
	add_child(model)
	model.build(id)
	add_child(preload("effects.gd").new())
	add_child(preload("car_audio.gd").new())
	add_child(splash)

func place(t: Transform3D) -> void:
	hold = false
	wheel_speed.fill(0)
	global_transform = t.translated(t.basis.y*.64)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	s = Track.locate(t.origin).s
	previous_speed = Vector3.ZERO
	steer = 0
	throttle = 0
	brake_amount = 0
	air = 0
	slip = 0
	gear = 1
	rpm = 950
	clutch = 0
	shift_timer = 0
	reset_physics_interpolation()

func speed_kmh() -> float:
	return linear_velocity.length()*3.6

func ghost_state() -> PackedFloat32Array:
	var p := global_position
	var q := global_basis.get_rotation_quaternion()
	return PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w,steer*steer_angle,spin])

func shift(g: int) -> void:
	if gear == g or shift_timer > 0 or g < -1 or g > 5: return
	gear = g
	gear_changed.emit(g)
	clutch = 0
	shift_timer = .38

func pilot(v: float) -> Vector3:
	var ahead := 5.0+maxf(v,0)*.52
	var delta := global_basis.transposed()*(Track.pos_at(s+ahead)-global_position)
	var turn := atan2(delta.x,-delta.z)
	var grip := ground_grip()
	var target := 33.5
	if s>4090 and s<4280: target = 15.5
	if id==&"compact":
		for crest in [620,1290,1780,3560]:
			if s>crest-90 and s<crest+55: target = minf(target,20.)
	for j in range(0,181,6):
		var curve := absf(Track.curvature_at(s+j))
		var limit := (4.12+.48*Weather.snow)*grip/maxf(curve,.001)+maxf(j-v*.6,0)*8.4*grip
		target = minf(target,sqrt(limit))
	return Vector3(clampf(turn*1.35/steer_angle,-1,1),clampf((target-v)*.85,0,1),clampf((v-target)*.55,0,1))

func ground_grip() -> float:
	return Weather.grip()*(1.-.068*Weather.wetness-.105*Weather.snow)

func drive(v: float,dt: float) -> float:
	var input := Vector3(Input.get_axis("steer_left","steer_right"),Input.get_action_strength("accelerate"),Input.get_action_strength("brake"))
	if autopilot: input = pilot(v)
	if not controls_enabled: input = Vector3(pilot(v).x,0,.8) if v>1.5 else Vector3.BACK
	hand = (not controls_enabled and v<1.5) or (not autopilot and Input.is_action_pressed("handbrake"))
	if not autopilot and Input.is_action_just_pressed("toggle_gearbox"): manual = not manual
	shift_timer = maxf(0,shift_timer-dt)
	if manual and not autopilot:
		if Input.is_action_just_pressed("shift_up"): shift(gear+1)
		if Input.is_action_just_pressed("shift_down"): shift(gear-1)
	else:
		if gear <= 0 and (input.y > .1 or autopilot) and v > -1: shift(1)
		elif controls_enabled and not autopilot and input.z > .2 and input.y < .1 and absf(v)<.6: shift(-1)
		elif gear > 0 and rpm > 4880 and v > 6 and controls_enabled: shift(gear+1)
		elif gear > 1 and rpm < 2780: shift(gear-1)
		if gear == -1: input = Vector3(input.x,input.z,input.y)
	steer = move_toward(steer,input.x,dt*(6 if absf(input.x)<.1 else 4))
	throttle = move_toward(throttle,input.y,dt*5)
	brake_amount = move_toward(brake_amount,input.z,dt*8)
	var ratio: float = RATIOS[gear] if gear >= 0 else -3.9
	var coupled := absf(v*ratio)*145.
	clutch = move_toward(clutch,1 if controls_enabled and gear != 0 and shift_timer < .27 else 0,dt*5)
	var revs := lerpf(950+throttle*4560,maxf(950+throttle*850,coupled),clutch)
	rpm = lerpf(rpm,minf(redline+80,revs),dt*12)
	var torque := float(spec[5])*1.64*(1.-.32*pow((rpm-3400.)/2800.,2))
	var power := torque*ratio*12.6*clutch*throttle*lerpf(.65,1.,smoothstep(10.,23.,absf(v))) if rpm < redline else 0.
	return power-signf(v)*clutch*mass*(1.-throttle)*absf(ratio)*.42

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if hold and state.linear_velocity.length_squared()<.35:
		state.transform = rest_pose
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO

func _physics_process(dt: float) -> void:
	if controls_enabled and not autopilot and Input.is_action_just_pressed("reset_car"):
		# The race handles keyboard and pad recovery with a time penalty.
		if not get_parent().has_method("reset_car"):
			place(Track.pose_at(s))
		return
	var loc := Track.locate(global_position,s)
	s = loc.s
	var b := global_basis
	var v := -linear_velocity.dot(b.z)
	steer_angle = .56/(1+.052*absf(v))
	var force := drive(v,dt)
	var speed := linear_velocity.length()
	var river := World.water_y(global_position.x,global_position.z)
	wading = World.is_water(global_position.x,global_position.z) and global_position.y<maxf(river,World.height_at(global_position.x,global_position.z))+1.2
	if wading:
		# The river takes hold of the car and stops it within a few lengths.
		force *= .25
		apply_central_force(-linear_velocity*mass*1.9)
		apply_torque((b.y.cross(Vector3.UP)*22.-angular_velocity*7.)*mass)
	if (linear_velocity-previous_speed).length()>3.5: hit.emit((linear_velocity-previous_speed).length())
	previous_speed = linear_velocity
	sand = Track.sand_at(s)
	var off := smoothstep(4.5,7.,absf(loc.lateral))
	# The same puddles as on the picture slow the car.
	var wet := Splash.depth_at(global_position.x,global_position.z)
	var resistance := .24+sand*.28+off*(1.2+3.*sand)/(1.+speed*.055)+wet*.85
	var drag := float(spec[5])*270./pow(float(spec[8])/3.6,3)
	apply_central_force(-linear_velocity*(drag*speed+mass*resistance/maxf(1,speed)))
	var support := 0.
	var skid := 0.
	var normals := PackedVector3Array()
	for i in 4:
		var p := global_transform*wheels[i]
		var ground := World.height_at(p.x,p.z)
		# In the river the car floats with the water up to its doors instead of vanishing.
		var afloat := wading and river-.75>ground
		travel[i] = clampf((river-.75 if afloat else ground)-p.y,-.25,.32)
		normals.append(Vector3.UP if afloat else World.normal_at(p.x,p.z))
	for i in 4:
		if travel[i]<=-.25: continue
		var arm := b*wheels[i]
		var vel := linear_velocity+angular_velocity.cross(arm)
		var n := normals[i]
		var load := mass*clampf(2.4525+travel[i]*42.-vel.dot(n)*4.7+(travel[i]-travel[i^1])*6.,0,19)
		if load <= 0: continue
		support += load
		var forward := (-b.z).rotated(b.y,-steer*steer_angle if i<2 else 0.).slide(n).normalized()
		var right := forward.cross(n)
		var along := vel.dot(forward)
		var side := vel.dot(right)
		var locked := hand and i>=2
		var mu := ground_grip()*float(spec[6])*.0065*(1.-.26*off-.08*sand)
		var cap := load*mu
		var angle := atan2(side,maxf(absf(along),4.))
		var brake := maxf(brake_amount,1 if locked else 0)
		var demand := force*.25-mass*brake*3.2*clampf(along,-1,1)
		# Implicit wheel inertia step. Tangential tread speed in m/s.
		var ref := maxf(absf(along),3.)
		var k := 9.*load/ref
		var effective_mass := mass*.012
		var tread := (effective_mass*wheel_speed[i]+dt*(demand+k*along))/(effective_mass+dt*k)
		wheel_speed[i] = 0. if locked else tread
		var ratio := (wheel_speed[i]-along)/ref
		var tyre := Vector2(ratio*9.,-angle*(2. if locked else (10. if i<2 else 12.)))*load
		skid = maxf(skid,maxf(smoothstep(.15,.45,absf(angle)),smoothstep(.10,.60,absf(ratio)))*smoothstep(1.,5.,speed))
		# Rounded friction peak, then progressive sliding on loose material.
		var use := tyre.length()/maxf(cap,1.)
		var slide := smoothstep(.11,.45,absf(angle))
		var scrub := .81-.036*Weather.wetness-.085*Weather.snow
		var budget := lerpf(1.-.12*slide,scrub,brake)
		if locked: budget = .66
		if use>.7:
			tyre *= minf(budget,.7+.3*(1.-exp((.7-use)/.30)))/use
		apply_force(n*load,arm)
		apply_force(forward*tyre.x+right*tyre.y,arm+b.y*.18)
	# The wheels carry the car. When it rolls, its body corners meet the ground instead of passing through.
	for i in 8:
		var arm := b*Vector3((half.x-.12)*(1 if i&1 else -1),1.02 if i&2 else -.12,(half.y-.25)*(1 if i&4 else -1))
		var p := global_position+arm
		var depth := World.height_at(p.x,p.z)-p.y
		if depth<=0.: continue
		var n := World.normal_at(p.x,p.z)
		var vel := linear_velocity+angular_velocity.cross(arm)
		var press := mass*clampf(depth*55.-vel.dot(n)*5.,0,34)
		var rub := vel.slide(n)
		apply_force(n*press-rub.normalized()*minf(press*.6,mass*2.2*rub.length()),arm)
	slip = lerpf(slip,minf(1,skid),dt*8)
	on_ground = support>0.
	roughness = lerpf(roughness,absf(travel[0]-travel[2])+absf(travel[1]-travel[3]),.25)
	var was_held := hold
	hold = false
	# Integrate lost support as vertical impulse, including near-weightless crests.
	if support<mass*3.7:
		air += dt*(1.-support/(mass*9.81))
	elif support>mass*7.:
		if air>=.13: landed.emit(air*9.81)
		air = 0
	if on_ground:
		apply_torque(-b.y*angular_velocity.dot(b.y)*mass*(.5 if hand else 2.1))
		if speed<.35 and (hand or throttle<.02 or brake_amount>.5):
			if not was_held: rest_pose = global_transform
			hold = true
	spin = fmod(spin-v*dt/.385,TAU)
	model.animate(steer*steer_angle,spin,travel)
