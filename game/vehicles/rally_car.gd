class_name RallyCar extends RigidBody3D

signal gear_changed(gear: int)
signal landed(strength: float)
signal hit(strength: float)

const DATA := [
	["jeep","Kesar 17","Open jeep","Short wheelbase, quick turn-in and strong low gears.","b48347",Settings.DRIVE_POWER[0],Settings.DRIVE_GRIP[0],Settings.DRIVE_MASS[0],Settings.DRIVE_TOP[0],.78,1.18,2.0],
	["wagon","Shigar 42","Station wagon","Heavy and planted across the fast plain.","d8ccb0",Settings.DRIVE_POWER[1],Settings.DRIVE_GRIP[1],Settings.DRIVE_MASS[1],Settings.DRIVE_TOP[1],.82,1.43,2.39],
	["pickup","Braldu 63","Double cab","Long travel and a lively unladen rear axle.","496978",Settings.DRIVE_POWER[2],Settings.DRIVE_GRIP[2],Settings.DRIVE_MASS[2],Settings.DRIVE_TOP[2],.81,1.54,2.58],
	["compact","Kacho 28","Three-door","A light, narrow truck for the tight sections.","7c886a",Settings.DRIVE_POWER[3],Settings.DRIVE_GRIP[3],Settings.DRIVE_MASS[3],Settings.DRIVE_TOP[3],.69,1.08,1.77]]
var ford_depth := 0.
var wet_brakes := 0.
var mud := false
var washboard := false
const Splash := preload("splash.gd")
const Controls := preload("controls.gd")
const RATIOS := Settings.DRIVE_RATIOS
var wheel_slip := PackedFloat32Array([0,0,0,0])
var wheel_load := PackedFloat32Array([0,0,0,0])
var wheel_surface := PackedFloat32Array([0,0,0,0])
var wheel_scrub := PackedVector3Array()
var keys := Controls.new()
var demand_input := Vector3.ZERO
var guided := false
var extra_grip := 1. # rivals only, by difficulty
var guidance := 0.
var turn_grip := 0.
var drift_side := 0.
var drift_target := 0.
var drift_tail := 0.
var drift_exit := 0.
var opposite_time := 0.
var spin_ready := true
var landing_time := 0.
var landing_loss := 0.
var power_scale := 1.0
var damage := preload("res://race/damage.gd").new()
var racing := false:
	set(value):
		racing = value
		collision_mask = 6 if value else 2
		max_contacts_reported = 8 if value else 0
var grip_scale := 1.0
var effects_level := 2
var detail := 0
var road_side := 0.
var pilot_offset := 0.
var pilot_limit := INF
var staging := false
var staged_hand := false
var launched := false
var paint_index := -1
var alternate_number := false
var wet_sample := 0.
var sample_tick := 0
var command: Variant = null
var audio := preload("car_audio.gd").new()
var wheel_spin := PackedFloat32Array([0,0,0,0])
var normals := PackedVector3Array()
var launch := 0.
var spring := 0.
var damper := 0.
var rotation_help := 0.
var loose := 0.
var donut := 0.
var lock_amount := 0.
var road_angle := 0.
var flare := 0.
var surface := 0.
var controls_enabled := false
var autopilot := false
var manual := false
var rpm := Settings.DRIVE_IDLE
var redline := Settings.DRIVE_REDLINE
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
var placed := false
var previous_speed := Vector3.ZERO
var steer_angle := Settings.DRIVE_LOCK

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
	var index: int = DATA.find(spec)
	launch = Settings.DRIVE_LAUNCH[index]
	spring = Settings.SPRING_RATE[index]
	damper = Settings.SPRING_DAMP[index]
	normals.resize(4)
	wheel_scrub.resize(4)
	wheels.clear()
	for z in [-1,1]:
		for x in [-1,1]:
			wheels.append(Vector3(x*spec[9],-Settings.SPRING_HEIGHT,z*spec[10]))

func _ready() -> void:
	Controls.ensure()
	if effects_level<2: set_process_input(false)
	if wheels.is_empty(): setup(id)
	can_sleep = false
	continuous_cd = true
	collision_layer = 4
	collision_mask = 6 if racing else 2
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0
	angular_damp = Settings.SPRING_DRAG
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3.UP*Settings.SPRING_COM
	inertia = mass*Vector3(half.y*Settings.SPRING_PITCH,half.y*Settings.SPRING_YAW,Settings.SPRING_ROLL)
	var box := BoxShape3D.new()
	box.size = Vector3(half.x*1.85,1.28,half.y*1.94)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position.y = .37
	add_child(collider)
	add_child(model)
	model.build(id)
	if paint_index>=0 and DisplayServer.get_name()!="headless":
		model.rival_finish(id,Color(DATA[paint_index][4]),alternate_number)
	add_child(preload("effects.gd").new())
	add_child(audio)
	add_child(splash)
	damage.changed.connect(_damage_changed)
	damage.impact.connect(func(_kind: int, kmh: float, _point: Vector3) -> void: hit.emit(kmh/3.6))
	if DisplayServer.get_name()!="headless": add_child(preload("crash_fx.gd").new())

func _damage_changed() -> void:
	power_scale = damage.power
	model.set_dents(damage.dents,damage.pushes,damage.count)

func place(t: Transform3D,station := INF) -> void:
	keys.clear_keys()
	_reset_drift()
	spin_ready = true
	landing_time = 0.
	landing_loss = 0.
	wheel_scrub.fill(Vector3.ZERO)
	staged_hand = false
	launched = false
	damage.clear_contact()
	wading = false
	ford_depth = 0.
	wet_brakes = 0.
	mud = false
	washboard = false
	hold = false
	placed = true
	wheel_speed.fill(0)
	wheel_spin.fill(spin)
	wheel_slip.fill(0)
	wheel_load.fill(0)
	wheel_surface.fill(0)
	travel.fill(0)
	on_ground = false
	hand = false
	rotation_help = 0.
	loose = 0.
	donut = 0.
	lock_amount = 0.
	road_angle = 0.
	roughness = 0.
	flare = 0.
	surface = 0.
	global_transform = t.translated(t.basis.y*Settings.SPRING_HEIGHT)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	s = Track.locate(t.origin).s if station==INF else fposmod(station,Track.length)
	road_side = 0.
	sample_tick = 0
	previous_speed = Vector3.ZERO
	steer = 0
	throttle = 0
	brake_amount = 0
	air = 0
	slip = 0
	gear = 1
	rpm = Settings.DRIVE_IDLE
	clutch = 0
	shift_timer = 0
	reset_physics_interpolation()

func speed_kmh() -> float:
	return linear_velocity.length()*3.6

func ghost_state() -> PackedFloat32Array:
	var p := global_position
	var q := global_basis.get_rotation_quaternion()
	return PackedFloat32Array([p.x,p.y,p.z,q.x,q.y,q.z,q.w,road_angle,spin])

func shift(g: int) -> void:
	if gear == g or shift_timer > 0 or g < -1 or g >= RATIOS.size(): return
	gear = g
	gear_changed.emit(g)
	clutch = 0
	shift_timer = Settings.DRIVE_SHIFT

func jump_marks() -> Variant:
	return Track.baked_jumps

func pilot(v: float) -> Vector3:
	var ahead := Track.preview(maxf(v,0))
	var aim := Track.pos_at(s+ahead)
	if pilot_offset!=0.:
		var tangent := Track.dir_at(s+ahead)
		aim += Vector3(-tangent.z,0.,tangent.x)*pilot_offset
	var delta := global_basis.transposed()*(aim-global_position)
	var turn := atan2(delta.x,-delta.z)
	var grip := ground_grip()
	var target := minf(Settings.DRIVE_CRUISE,pilot_limit)
	if World.deosai:
		var plan := Track.speed_plan(grip)
		target=minf(target,minf(plan[Track.index(s)],plan[Track.index(s+v*Settings.DRIVE_MARGIN)]))
		return Vector3(clampf(turn*Settings.DRIVE_AIM/steer_angle,-1,1),clampf((target-v)*Settings.DRIVE_PILOT_GAS,0,1),clampf((v-target)*Settings.DRIVE_PILOT_BRAKE,0,1))
	for jump in jump_marks():
		var crest: float = jump.s if jump is Dictionary else jump
		var gap := wrapf(crest-s,-Track.length*.5,Track.length*.5)
		if gap>Settings.DRIVE_APPROACH or gap < -Settings.DRIVE_RUNOUT: continue
		var jump_limit := Settings.DRIVE_SHORT_JUMP if id==&"compact" else Settings.DRIVE_JUMP
		target = minf(target,jump_limit)
	var tight: float = World.map_data.tight_crest-s
	if tight> -Settings.DRIVE_RUNOUT and tight<Settings.DRIVE_APPROACH: target = minf(target,Settings.DRIVE_TIGHT_JUMP)
	for j in range(0,Settings.DRIVE_PLAN+1,Settings.DRIVE_STRIDE):
		var curve := absf(Track.curvature_at(s+j))
		var limit := (Settings.DRIVE_CORNER+Settings.DRIVE_ICE_CORNER*Weather.snow)*grip/maxf(curve,.001)
		limit += maxf(j-v*Settings.DRIVE_MARGIN,0)*Settings.DRIVE_DECEL*grip
		target = minf(target,sqrt(limit))
	return Vector3(clampf(turn*Settings.DRIVE_AIM/steer_angle,-1,1),clampf((target-v)*Settings.DRIVE_PILOT_GAS,0,1),clampf((v-target)*Settings.DRIVE_PILOT_BRAKE,0,1))

func ground_grip() -> float:
	return Weather.grip()*(1.-Settings.DRIVE_RAIN*Weather.wetness-Settings.DRIVE_SNOW*Weather.snow)*maxf(grip_scale,0.)

func _input(event: InputEvent) -> void:
	if command==null and not autopilot and not freeze and (controls_enabled or staging):
		keys.record(event)

func _notification(what: int) -> void:
	if what==NOTIFICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		keys.clear_keys()
		if what!=NOTIFICATION_PAUSED and command==null and not autopilot:
			for action: StringName in Controls.ACTIONS:
				if InputMap.has_action(action): Input.action_release(action)

func drive(v: float,dt: float) -> float:
	var player: bool = not autopilot and command == null
	guided = player and controls_enabled
	var input := Vector3.ZERO
	if player: input = keys.sample()
	demand_input = input
	if staging and player:
		if keys.hand: staged_hand = true
		elif staged_hand: launched = true
	elif not controls_enabled:
		input = Vector3(pilot(v).x,0,Settings.DRIVE_FINISH_BRAKE) if v>Settings.DRIVE_COAST else Vector3.BACK
		if player and v<Settings.DRIVE_COAST: input.y = Input.get_action_strength("accelerate")
	elif command is Vector3:
		input = command
	elif autopilot:
		input = pilot(v)
	hand = (not staging and not controls_enabled and v<Settings.DRIVE_COAST) or (player and keys.hand)
	if player and Input.is_action_just_pressed("toggle_gearbox"): manual = not manual
	shift_timer = maxf(0,shift_timer-dt)
	if manual and player:
		if Input.is_action_just_pressed("shift_up"): shift(gear+1)
		if Input.is_action_just_pressed("shift_down"): shift(gear-1)
	else:
		if gear <= 0 and (input.y>Settings.DRIVE_AUTO_GAS or not player) and v > -Settings.DRIVE_FORWARD_SPEED: shift(1)
		elif player and controls_enabled and input.z>Settings.DRIVE_AUTO_BRAKE and input.y<Settings.DRIVE_AUTO_GAS and absf(v)<Settings.DRIVE_REVERSE_SPEED: shift(-1)
		elif gear>0 and controls_enabled and v*float(RATIOS[gear])*Settings.DRIVE_RPM>Settings.DRIVE_UP: shift(gear+1)
		elif gear>1 and v*float(RATIOS[gear])*Settings.DRIVE_RPM<Settings.DRIVE_DOWN: shift(gear-1)
		if gear == -1: input = Vector3(input.x,input.z,input.y)
	var rate := lerpf(Settings.DRIVE_RATE,Settings.DRIVE_FAST_RATE,smoothstep(0.,Settings.DRIVE_FAST,absf(v)))
	if is_zero_approx(input.x): rate = Settings.DRIVE_CENTER
	if guided:
		rate = lerpf(Settings.DRIVE_BITE,Settings.DRIVE_BUILD,absf(steer))
		rate *= 1.-Settings.DRIVE_SOFTEN*smoothstep(Settings.DRIVE_GUIDE,Settings.DRIVE_CRUISE,absf(v))
		if input.x*steer<0.: rate = Settings.DRIVE_CHANGE
		elif absf(input.x)<absf(steer): rate = Settings.DRIVE_RETURN
	steer = move_toward(steer,input.x,dt*rate)
	throttle = move_toward(throttle,input.y,dt*Settings.DRIVE_GAS)
	brake_amount = move_toward(brake_amount,input.z,dt*Settings.DRIVE_BRAKE_RATE)
	var ratio: float = RATIOS[gear] if gear >= 0 else -Settings.DRIVE_REVERSE
	var coupled := absf(v*ratio)*Settings.DRIVE_RPM
	clutch = move_toward(clutch,1. if (controls_enabled or (staging and launched)) and gear != 0 and shift_timer<Settings.DRIVE_ENGAGE else 0.,dt*Settings.DRIVE_CLUTCH)
	var free_revs := Settings.DRIVE_IDLE+throttle*Settings.DRIVE_FREE
	var loaded := maxf(Settings.DRIVE_IDLE+throttle*Settings.DRIVE_LAUNCH_RPM,coupled)
	var revs := lerpf(free_revs,loaded,clutch)
	if shift_timer>0.:
		revs = loaded*(1.-Settings.DRIVE_DIP*shift_timer/Settings.DRIVE_SHIFT)
	elif not on_ground:
		revs = maxf(revs,free_revs)
	else:
		revs += flare*throttle*Settings.DRIVE_FLARE
	rpm = lerpf(rpm,clampf(revs,Settings.DRIVE_IDLE,redline),dt*Settings.DRIVE_RESPONSE)
	var torque := float(spec[5])*Settings.DRIVE_TORQUE*(1.-Settings.DRIVE_TAPER*pow((rpm-Settings.DRIVE_PEAK)/Settings.DRIVE_BAND,2))
	var power := torque*ratio*Settings.DRIVE_FINAL*clutch*throttle*lerpf(launch,1.,smoothstep(Settings.DRIVE_LOW,Settings.DRIVE_HIGH,absf(v)))
	power *= 1.-smoothstep(redline-Settings.DRIVE_LIMIT_BAND,redline,coupled)
	if World.deosai: power *= lerpf(1.,World.map_data.power_scale,Settings.DRIVE_ALTITUDE)
	return power*maxf(0.,power_scale)-signf(v)*clutch*mass*(1.-throttle)*absf(ratio)*Settings.DRIVE_OVERRUN

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if effects_level<2:
		# The same rated limit applies to every plan, including downhill and catch-up.
		state.linear_velocity = state.linear_velocity.limit_length(float(spec[8])/3.6)
	if racing and controls_enabled and not placed: damage.contacts(state,previous_speed)
	if hold and state.linear_velocity.length_squared()<Settings.DRIVE_HOLD_LIMIT*Settings.DRIVE_HOLD_LIMIT:
		state.transform = rest_pose
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO

func _reset_drift() -> void:
	rotation_help = 0.
	drift_side = 0.
	drift_target = 0.
	drift_tail = 0.
	drift_exit = 0.
	opposite_time = 0.
	guidance = 0.

func _drift(speed: float,beta: float,dt: float) -> void:
	var key := demand_input.x
	var soft := maxf(surface,maxf(Weather.wetness,Weather.snow))
	var minimum := Settings.DRIFT_START-Settings.DRIFT_KEEP if drift_side!=0. else Settings.DRIFT_START
	if hand and absf(key)>Settings.DRIFT_TRIGGER and speed>minimum and (on_ground or drift_side!=0.):
		# A short countersteer trims the slide. Hold it to change sides.
		opposite_time = opposite_time+dt if key*drift_side<0. else 0.
		if drift_side==0. or opposite_time>=Settings.DRIFT_SWAP:
			drift_side = signf(key)
			opposite_time = 0.
		var trim := Settings.DRIFT_TRIM if opposite_time>0. else absf(key)
		drift_target = drift_side*trim*(Settings.DRIFT_BASE+Settings.DRIFT_POWER*throttle+Settings.DRIFT_SAND*soft)
		drift_exit = Settings.DRIFT_EXIT+Settings.DRIFT_WET_EXIT*soft
	else:
		if drift_side!=0.: drift_tail = beta
		drift_side = 0.
		opposite_time = 0.
		drift_exit = maxf(0.,drift_exit-dt)
		drift_target = drift_tail*smoothstep(Settings.DRIFT_EXIT-Settings.DRIFT_UNWIND,Settings.DRIFT_EXIT,drift_exit)
	rotation_help = smoothstep(0.,Settings.DRIFT_UNWIND,drift_exit)*(1.-donut)

func _slide_inputs(v: float,speed: float,side: float,beta: float,grip: float,dt: float) -> void:
	# Only a rival command can deliberately upset the rear axle on the foot brake.
	var braking := 0.
	if command!=null and controls_enabled and not wading:
		braking = brake_amount*smoothstep(Settings.DRIFT_TRIGGER,1.,absf(steer))*smoothstep(Settings.DRIFT_START,Settings.DRIFT_FULL,v+loose*Settings.DRIFT_KEEP)
	loose = move_toward(loose,braking,dt*(Settings.DRIFT_ATTACK if braking>loose else Settings.DRIFT_RELEASE))
	var active := guided and not wading and gear>0
	if active:
		_drift(speed,beta,dt)
	elif guidance>0. or drift_exit>0.:
		_reset_drift()
	var spin_key := 0.
	if not hand or minf(absf(demand_input.x),demand_input.y)<Settings.DRIFT_DONUT_KEY:
		spin_ready = true
	elif speed>=Settings.DRIFT_DONUT_HIGH or drift_exit>0.:
		spin_ready = false
	elif active and spin_ready and power_scale>0.:
		spin_key = smoothstep(Settings.DRIFT_DONUT_KEY,1.,minf(absf(steer),throttle))
		spin_key *= (1.-smoothstep(Settings.DRIFT_DONUT_LOW,Settings.DRIFT_DONUT_HIGH,speed))*(1.-brake_amount)
	donut = move_toward(donut,spin_key,dt*(Settings.DRIFT_DONUT_IN if spin_key>donut else Settings.DRIFT_DONUT_OUT))
	# A straight handbrake locks the axle. A powered drift lets it spin instead.
	var lock_rear := hand and drift_side==0. and spin_key==0.
	lock_amount = move_toward(lock_amount,1. if lock_rear else 0.,dt*(Settings.DRIFT_ATTACK if lock_rear else Settings.DRIFT_RELEASE))
	if active:
		guidance = smoothstep(Settings.DRIVE_WALK,Settings.DRIVE_GUIDE,v)*(1.-donut)
		turn_grip = grip*(1.-Settings.DRIVE_SAND_LOSS*surface)
		# Use slip relative to the moving front axle when turning. Centre
		# the wheels on release unless we are countersteering a slide.
		var yaw := -angular_velocity.dot(global_basis.y)
		var flow := atan2(side+yaw*float(spec[10]),maxf(v,Settings.DRIVE_SIDE_REF))
		# At 1.8 widths past the knee the exponential reaches 95% of grip.
		var peak := turn_grip*(Settings.DRIVE_KNEE+(1.-Settings.DRIVE_KNEE)*Settings.DRIVE_SLIP_PEAK)/Settings.DRIVE_FRONT
		var aim := lerpf(steer*Settings.DRIVE_LOCK,flow*maxf(absf(steer),rotation_help)+steer*peak,guidance)
		road_angle = clampf(aim,-Settings.DRIVE_LOCK,Settings.DRIVE_LOCK)
		return
	# Pilot and rival commands already encode a wheel angle via steer_angle.
	rotation_help = maxf(loose,move_toward(rotation_help,0.,dt*Settings.DRIFT_FADE))
	var counter := clampf(beta*Settings.DRIFT_COUNTER*rotation_help,-steer_angle,steer_angle)
	road_angle = clampf(steer*steer_angle-counter,-steer_angle,steer_angle)

func _balance(b: Basis,v: float,side: float,beta: float,support: float,traction: Vector3,moment: float) -> void:
	var yaw := -angular_velocity.dot(b.y)
	var damping := lerpf(Settings.DRIFT_YAW,Settings.DRIFT_HAND_YAW,lock_amount)
	var twist := -yaw*damping*mass
	var planted := clampf(support/(mass*9.81),0.,1.)
	if not guided and rotation_help>0.:
		var target := loose*(Settings.DRIFT_ANGLE+surface*Settings.DRIFT_LOOSE)
		target = lerpf(target,Settings.DRIFT_HAND,lock_amount)*steer
		target += beta*throttle*Settings.DRIFT_POWER_HOLD*(1.-absf(steer))
		var rate := clampf((target-beta)*Settings.DRIFT_CATCH,-Settings.DRIFT_RATE,Settings.DRIFT_RATE)
		twist = lerpf(twist,(rate-yaw)*inertia.y*Settings.DRIFT_RESPONSE,rotation_help)
	if donut>0.:
		# Bleed the front axle's ground speed while the rear spins round it.
		var pivot := b.x*(side+yaw*float(spec[10]))-b.z*v
		var pull := pivot.slide(Vector3.UP)*Settings.DRIFT_DONUT_PULL
		pull /= sqrt(1.+pull.length_squared()/(Settings.DRIFT_DONUT_CAP*Settings.DRIFT_DONUT_CAP))
		apply_central_force(-pull*mass*donut*planted)
		twist = lerpf(twist,(steer*Settings.DRIFT_DONUT_RATE-yaw)*inertia.y*Settings.DRIFT_RESPONSE,donut)
	if guidance>0. and planted>0.:
		var speed := maxf(Settings.DRIVE_SIDE_REF,sqrt(v*v+side*side))
		# Follow the turn actually made by the tyres. At the grip limit the
		# path opens up instead of the body continuing to rotate on its own.
		var path := (v*traction.dot(b.x)+side*traction.dot(b.z))/(mass*speed*speed)
		# With the wheels straight, following lateral tyre noise would
		# amplify tiny left/right load differences during launch.
		path *= maxf(rotation_help,smoothstep(0.,Settings.DRIFT_TRIGGER,absf(steer)))
		var target := lerpf(steer*Settings.DRIVE_SLIP,drift_target,rotation_help)
		var follow := lerpf(Settings.DRIVE_ALIGN,Settings.DRIFT_FOLLOW,rotation_help)
		var rate := path+clampf((target-beta)*follow,-Settings.DRIFT_RATE,Settings.DRIFT_RATE)
		var correction := (rate-yaw)*Settings.DRIVE_YAW
		if drift_side!=0. and throttle>0.:
			# Feed power along the path to offset scrub, keeping drag and braking.
			var direction := (b.x*side-b.z*v)/speed
			var carry := -mass*speed*Settings.DRIFT_DRAG-traction.dot(direction)
			apply_central_force(direction*carry*planted*throttle*minf(power_scale,1.)*(1.-brake_amount))
		# Blend the measured tyre moment towards the requested yaw acceleration.
		twist = lerpf(twist,correction*inertia.y-moment,guidance*(1.-Settings.DRIVE_NATURAL*(1.-rotation_help)))
	if guided and planted>0. and not wading:
		# At walking speed, turn around the rear axle without letting full
		# parking lock pull the body sideways as the clutch takes up.
		if gear>0 and v>=0. and v<Settings.DRIVE_SIDE_REF and not hand and donut==0.:
			var parking := 1.-smoothstep(Settings.DRIVE_GUIDE,Settings.DRIVE_SIDE_REF,v)
			var rate := v*tan(steer*Settings.DRIVE_LOCK)/(2.*float(spec[10]))
			var force := mass*(v*yaw-side*Settings.DRIVE_PARK_ALIGN)-traction.dot(b.x)
			apply_central_force(b.x*force*parking*planted)
			twist = lerpf(twist,(rate-yaw)*inertia.y*Settings.DRIVE_YAW-moment,parking)
		# Raise the effective roll centre while preserving pitch on the brakes.
		apply_torque(-b.z*traction.dot(b.x)*Settings.SPRING_STABILITY-b.x*traction.dot(b.z)*Settings.SPRING_TRANSFER)
	elif extra_grip>1.:
		# A rival with extra grip would otherwise roll over on landing.
		apply_torque(-b.z*traction.dot(b.x)*Settings.SPRING_STABILITY)
	apply_torque(-b.y*twist*planted-b.z*angular_velocity.dot(b.z)*mass*Settings.SPRING_ROLL_DAMP*planted)
	if support<mass*Settings.SPRING_LIGHT and not wading:
		var ahead := global_position+linear_velocity*Settings.SPRING_AHEAD
		var up := World.normal_at(ahead.x,ahead.z)
		var level := b.y.cross(up)*Settings.SPRING_LEVEL
		if guided:
			# Up lifts the nose. Keep rotation off the lip and fade input
			# into the attitude limit, leaving the restoring torque active.
			var pitch := -b.z.dot(up)
			var pedal := demand_input.y-demand_input.z
			var trim := 1.-smoothstep(0.,Settings.SPRING_TRIM_LIMIT,pitch*signf(pedal))
			level += b.x*(Settings.SPRING_NOSE*Settings.SPRING_LEVEL+pedal*trim*Settings.SPRING_PITCH_TRIM)
			level -= b.y*steer*Settings.SPRING_YAW_TRIM
			var tilt := smoothstep(0.,Settings.SPRING_TRIM_LIMIT,b.y.cross(up).length())
			level -= angular_velocity.slide(b.y)*lerpf(Settings.SPRING_FLIGHT_DAMP,Settings.SPRING_AIR_DAMP,tilt)
			level += b.y*yaw*Settings.SPRING_FLIGHT_YAW
		else:
			level -= angular_velocity*Settings.SPRING_AIR_DAMP
		apply_torque(level*mass*(1.-planted))

func _physics_process(dt: float) -> void:
	if controls_enabled and command == null and not autopilot and Input.is_action_just_pressed("reset_car"):
		if not get_parent().has_method("reset_car"): place(Track.pose_at(s))
		return
	if freeze: return
	var rival := effects_level<2
	var tangent := Vector3.ZERO
	if rival:
		# At 178 km/h each 60 Hz tick covers 0.83 m, below either map's 2 m step. Project from the last known point.
		tangent = Track.dir_at(s)
		var offset := global_position-Track.pos_at(s)
		s = fposmod(s+clampf(offset.x*tangent.x+offset.z*tangent.z,-Track.step,Track.step),Track.length)
		road_side = offset.z*tangent.x-offset.x*tangent.z
		sample_tick += 1
	else:
		var loc := Track.locate(global_position,s)
		s = loc.s
		road_side = loc.lateral
		tangent = Track.dir_at(s)
	var b := global_basis
	var v := -linear_velocity.dot(b.z)
	if placed:
		# Tests and rolling starts may supply velocity immediately after place().
		placed = false
		previous_speed = linear_velocity
		wheel_speed.fill(v)
	var lateral := linear_velocity.dot(b.x)
	var beta := atan2(-lateral,maxf(v,Settings.DRIVE_SIDE_REF))
	steer_angle = Settings.DRIVE_LOCK/(1.+Settings.DRIVE_FADE*absf(v))
	var force := drive(v,dt)
	var speed := linear_velocity.length()
	var river := World.water_y(global_position.x,global_position.z)
	if World.deosai:
		var at := Track.index(s)
		var close := absf(road_side)<=Track.half_width+Settings.MAP_RUNOFF
		var contact := global_position.y < World.height_at(global_position.x,global_position.z)+Settings.DRIVE_RIVER_REACH
		ford_depth = Track.fords[at] if close and contact else 0.
		mud = close and contact and Track.peat[at]!=0
		washboard = close and Track.corrugations[at]!=0
		wet_brakes = maxf(0.,wet_brakes-dt)
		if ford_depth>0.:
			wet_brakes = Settings.MAP_WET_TIME
			apply_central_force(-linear_velocity.slide(Vector3.UP)*mass*Settings.MAP_FORD_DRAG*ford_depth)
	wading = ford_depth<=0. and World.is_water(global_position.x,global_position.z) and global_position.y<maxf(river,World.height_at(global_position.x,global_position.z))+World.map_data.get("river_reach",Settings.DRIVE_RIVER_REACH)
	if wading:
		force *= Settings.DRIVE_RIVER_POWER
		apply_central_force(-linear_velocity*mass*Settings.DRIVE_RIVER_DRAG)
		apply_torque((b.y.cross(Vector3.UP)*Settings.DRIVE_RIVER_LEVEL-angular_velocity*Settings.DRIVE_RIVER_DAMP)*mass)
	var impulse := (linear_velocity-previous_speed).length()
	if not racing and impulse>Settings.SPRING_HIT: hit.emit(impulse)
	previous_speed = linear_velocity
	var across := Vector3(-tangent.z,0.,tangent.x)
	surface = 0.
	var shared := Vector3.UP
	if rival:
		shared = normals[0] if detail==2 and sample_tick%3!=1 else World.normal_at(global_position.x,global_position.z)
	for i in 4:
		var arm := b*wheels[i]
		var p := global_position+arm
		var edge := absf(road_side+arm.dot(across))
		wheel_surface[i] = smoothstep(Track.half_width-Settings.DRIVE_EDGE,Track.half_width+Settings.DRIVE_EDGE,edge)
		surface += wheel_surface[i]*.25
		var ground := World.height_at(p.x,p.z)
		if washboard:
			ground += Settings.MAP_WASHBOARD*sin((s+arm.dot(tangent))*TAU/Settings.MAP_RIPPLE)
		var afloat := wading and river-Settings.DRIVE_RIVER_DEPTH>ground
		travel[i] = clampf((river-Settings.DRIVE_RIVER_DEPTH if afloat else ground)-p.y,-Settings.SPRING_DROOP,Settings.SPRING_BUMP)
		normals[i] = Vector3.UP if afloat else (shared if rival else World.normal_at(p.x,p.z))
	sand = Track.sand_at(s)
	if not rival or sample_tick%6==1:
		wet_sample = Splash.depth_at(global_position.x,global_position.z)
	var resistance := Settings.DRIVE_ROLL+surface*(Settings.DRIVE_SAND_ROLL+Settings.DRIVE_DEEP*sand)+wet_sample*Settings.DRIVE_WATER
	if World.deosai:
		resistance = Settings.DRIVE_ROLL+Settings.MAP_GRAVEL_ROLL+surface*Settings.MAP_TURF_ROLL+wet_sample*Settings.DRIVE_WATER
		if mud: resistance += Settings.MAP_MUD_DRAG*(1.+Weather.wetness)
	if not rival:
		var limit := Settings.DRIVE_WILD_SPEED/3.6
		resistance += Settings.DRIVE_WILD*smoothstep(Settings.DRIVE_WILD_EDGE.x,Settings.DRIVE_WILD_EDGE.y,absf(road_side)-Track.half_width)*smoothstep(limit.x,limit.y,speed)
	var rated := float(spec[8])/3.6
	var scale_factor := maxf(power_scale,Settings.DRIVE_MIN_SCALE)
	var coefficient := Settings.DRIVE_DRAG+Settings.DRIVE_EXTRA_DRAG*smoothstep(Settings.DRIVE_DRAG_START,1.,speed/(rated*scale_factor))
	var drag := float(spec[5])*coefficient/(rated*rated*rated)
	# Scale power against quadratic drag so damage also changes terminal speed.
	drag /= scale_factor
	apply_central_force(-linear_velocity*drag*speed)
	var support := 0.
	var skid := 0.
	var grip := ground_grip()*float(spec[6])*Settings.DRIVE_MU
	if mud: grip *= 1.-Settings.MAP_MUD_LOSS
	grip *= extra_grip
	if guided: grip *= 1.+Settings.DRIVE_KEEN*absf(steer)*(1.-maxf(rotation_help,loose))*(1.-lock_amount)*(1.-donut)
	_slide_inputs(v,speed,lateral,beta,grip,dt)
	if guided and drift_side==0.:
		force *= 1.-Settings.DRIVE_SHED*steer*steer*smoothstep(Settings.DRIVE_GUIDE,Settings.DRIVE_PUSH,v)
	var traction := Vector3.ZERO
	var moment := 0.
	var scrub := Settings.DRIVE_SCRUB-Settings.DRIVE_WET_SCRUB*Weather.wetness-Settings.DRIVE_ICE_SCRUB*Weather.snow
	var com := b*center_of_mass
	var front := (-b.z).rotated(b.y,-road_angle)
	var touchdown := guided and not wading and (air>=Settings.SPRING_AIR or landing_time>0.)
	flare = donut
	for i in 4:
		wheel_load[i] = 0.
		wheel_slip[i] = 0.
		if travel[i]<=-Settings.SPRING_DROOP: continue
		var arm := b*wheels[i]
		var vel := linear_velocity+angular_velocity.cross(arm-com)
		var n := normals[i]
		var compression := -vel.dot(n)
		var bump := maxf(0.,travel[i]-Settings.SPRING_STOP)
		var damping := damper+Settings.SPRING_LAND*smoothstep(Settings.SPRING_SOFT,Settings.SPRING_HARD,compression)
		if touchdown:
			damping -= Settings.SPRING_BLOWOFF*smoothstep(Settings.SPRING_SOFT,Settings.SPRING_HARD,compression)
			if compression<0.: damping += Settings.SPRING_REBOUND
		var press := 9.81*.25+travel[i]*spring+compression*damping+bump*bump*Settings.SPRING_PROGRESSIVE
		press += (travel[i]-travel[i^1])*Settings.SPRING_BAR
		var load := mass*clampf(press,0.,Settings.SPRING_LIMIT)*smoothstep(-Settings.SPRING_DROOP,-9.81*.25/spring,travel[i])
		if load<=0.: continue
		wheel_load[i] = minf(1.5,load/(mass*9.81*.25))
		support += load
		var rear := i>=2
		var forward := (-b.z if rear else front).slide(n).normalized()
		var right := forward.cross(n)
		var along := vel.dot(forward)
		var side := vel.dot(right)
		var angle := atan2(side,maxf(absf(along),Settings.DRIVE_SIDE_REF))
		var locked := lock_amount if rear else 0.
		var brake := maxf(brake_amount*(1.-Settings.MAP_WET_LOSS*wet_brakes/Settings.MAP_WET_TIME),locked)
		if not rear: brake *= lerpf(1.,Settings.DRIFT_FRONT,loose)
		var demand := force*.25*(1.+donut if rear else 1.-donut)
		demand -= mass*brake*Settings.DRIVE_BRAKE*clampf(along/Settings.DRIVE_ABS,-1,1)
		# Implicit tread speed in m/s. Lock and powered spin share the same friction circle.
		var ref := maxf(absf(along),Settings.DRIVE_REF)
		var k := Settings.DRIVE_LONG*load/ref
		var effective_mass := mass*Settings.DRIVE_INERTIA
		var tread := (effective_mass*wheel_speed[i]+dt*(demand+k*along))/(effective_mass+dt*k)
		if rear: tread = lerpf(tread,along+Settings.DRIFT_DONUT_TREAD,donut)
		wheel_speed[i] = tread*(1.-locked)
		var ratio := (wheel_speed[i]-along)/ref
		var stiffness := lerpf(Settings.DRIVE_REAR,Settings.DRIFT_LOCK_STIFF,locked) if rear else Settings.DRIVE_FRONT
		var tyre := Vector2(ratio*Settings.DRIVE_LONG,-angle*stiffness)
		var loss := Settings.MAP_TURF_LOSS if World.deosai else Settings.DRIVE_SAND_LOSS
		var mu := grip*(1.-loss*wheel_surface[i])*(1.+Settings.DRIVE_LOAD*(1.-wheel_load[i]))
		var budget := lerpf(1.,scrub,brake)
		budget = lerpf(budget,Settings.DRIFT_LOCKED,locked)
		budget *= lerpf(1.,scrub,smoothstep(Settings.DRIFT_SCRUB_START,Settings.DRIFT_SCRUB_FULL,absf(angle))*(1.-brake))
		if rear:
			budget *= lerpf(1.,Settings.DRIFT_REAR,loose)
			budget *= lerpf(1.,Settings.DRIFT_DONUT_GRIP,donut)
		var cap := mu*budget
		var use := tyre.length()
		var knee := Settings.DRIVE_KNEE*cap
		if use>knee:
			var width := cap-knee
			tyre *= (knee+width*(1.-exp((knee-use)/maxf(width,.00001))))/use
		var spinning := smoothstep(Settings.DRIFT_SPIN_START,Settings.DRIFT_SPIN_FULL,absf(ratio))
		if ratio>0.: flare = maxf(flare,spinning)
		var sliding := smoothstep(Settings.DRIFT_SKID_START,Settings.DRIFT_SKID_FULL,absf(angle))
		wheel_slip[i] = maxf(sliding,spinning*smoothstep(Settings.DRIFT_SKID_LOW,Settings.DRIFT_SKID_HIGH,speed))
		if guided and donut==0.:
			wheel_slip[i] *= rotation_help
		skid = maxf(skid,wheel_slip[i])
		if guided:
			# At parking speed avoid spending launch torque scrubbing the
			# steered tyres across the ground while the body pivots.
			if not rear and not hand and v>=0. and v<Settings.DRIVE_SIDE_REF:
				var scrub_drag := maxf(0.,right.dot(b.z)*tyre.y*load)
				var assist := 1.-smoothstep(Settings.DRIVE_WALK,Settings.DRIVE_SIDE_REF,v)
				apply_central_force(-b.z*scrub_drag*assist*throttle*minf(power_scale,1.))
			var contact := (forward*tyre.x+right*tyre.y)*load
			wheel_scrub[i] = right*side+forward*(along-wheel_speed[i])
			traction += contact
			moment -= (arm-com).cross(contact).dot(b.y)
		elif extra_grip>1.: traction += right*tyre.y*load
		apply_force((n+forward*tyre.x+right*tyre.y)*load,arm)
	if support>0.:
		apply_central_force(-linear_velocity*mass*resistance/maxf(Settings.DRIVE_ROLL_REF,speed)*minf(1.,support/(mass*9.81)))
	# The wheels carry the car. When it rolls, its body corners meet the ground instead of passing through.
	var check_body := not rival or b.y.y<.94 or not on_ground or travel[0]>.2 or travel[1]>.2 or travel[2]>.2 or travel[3]>.2
	for i in (8 if check_body else 0):
		var arm := b*Vector3((half.x-.12)*(1 if i&1 else -1),1.02 if i&2 else -.12,(half.y-.25)*(1 if i&4 else -1))
		var p := global_position+arm
		var depth := World.height_at(p.x,p.z)-p.y
		if depth<=0.: continue
		var n := World.normal_at(p.x,p.z)
		var vel := linear_velocity+angular_velocity.cross(arm-com)
		var press := mass*clampf(depth*Settings.SPRING_CORNER-vel.dot(n)*Settings.SPRING_CORNER_DAMP,0,Settings.SPRING_CORNER_CAP)
		var rub := vel.slide(n)
		apply_force(n*press-rub.normalized()*minf(press*Settings.SPRING_RUB,mass*Settings.SPRING_RUB_RATE*rub.length()),arm)
	slip = lerpf(slip,minf(1,skid),dt*Settings.DRIFT_SKID_RATE)
	on_ground = support>0.
	roughness = lerpf(roughness,absf(travel[0]-travel[2])+absf(travel[1]-travel[3]),Settings.SPRING_ROUGH)
	var was_held := hold
	hold = false
	# Integrate lost support as vertical impulse, including near-weightless crests.
	if support<mass*Settings.SPRING_LIGHT:
		air += dt*(1.-support/(mass*9.81))
		if guided and support<=0. and not wading:
			var down := Settings.SPRING_DOWN*smoothstep(Settings.DRIVE_JUMP,Settings.DRIVE_CRUISE,speed)
			apply_central_force(Vector3.UP*mass*9.81*(Settings.SPRING_FLOAT-down))
	elif support>mass*Settings.SPRING_HEAVY:
		if air>=Settings.SPRING_AIR:
			var strength := air*9.81
			if guided and not wading:
				var up := (normals[0]+normals[1]+normals[2]+normals[3]).normalized()
				strength = maxf(strength,-linear_velocity.dot(up))
				var tilt := b.y.cross(up).length()
				landing_loss = Settings.SPRING_LOSS*smoothstep(Settings.SPRING_BAD,Settings.SPRING_HARSH,tilt)
				landing_time = Settings.SPRING_SETTLE
			landed.emit(strength)
		air = 0
	if landing_time>0.:
		if on_ground and landing_loss>0.:
			apply_central_force(-linear_velocity.slide(Vector3.UP)*mass*landing_loss/Settings.SPRING_SETTLE)
		landing_time = maxf(0.,landing_time-dt)
	_balance(b,v,lateral,beta,support,traction,moment)
	if on_ground and speed<Settings.DRIVE_STOP and ((staging and not launched) or (hand and donut==0.) or throttle<Settings.DRIVE_IDLE_PEDAL or brake_amount>Settings.DRIVE_PARK_BRAKE):
		if not was_held: rest_pose = global_transform
		hold = true
	spin = fmod(spin-v*dt/Settings.SPRING_RADIUS,TAU)
	for i in 4:
		wheel_spin[i] = fmod(wheel_spin[i]-wheel_speed[i]*dt/Settings.SPRING_RADIUS,TAU)
	if rival and (detail==2 or (detail==1 and sample_tick%2==0) or DisplayServer.get_name()=="headless"): return
	model.animate(road_angle,spin,travel,wheel_spin)
