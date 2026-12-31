extends Node3D
## Television coverage of the finished lap: trackside, tracking, onboard and drone shots.
const NAMES := ["Director","Trackside","Low front","Side","Wheel","Rear","Drone","Onboard"]
const ORDER := [1,3,1,2,4,1,6,7,1,5,3,1,2]
var car := preload("replay_car.gd").new()
var eye := Camera3D.new()
var run
var change_shot := Callable()
var clock := 0.
var length := 0.
var s := 0.
var choice := 0               ## 0 lets the director cut, others hold one kind of shot
var shot := 1
var turn := 0
var age := 0.
var heading := Vector3.FORWARD
var stand := Vector3.ZERO
var side := 1.
var floor_y := 0.
var last := Vector3.ZERO

func open(lap,id: StringName) -> void:
	run = lap
	length = float(run.frames.size()/run.STRIDE-1)/15.
	process_priority = 40
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(car)
	car.setup(id)
	eye.near = .05
	eye.far = 40000
	add_child(eye)
	car.pose(run,0.,.016)
	last = car.global_position
	heading = -car.global_basis.z
	cut()

func finished() -> bool:
	return clock>=length

func skip(seconds: float) -> void:
	clock = clampf(clock+seconds,0.,maxf(0.,length-.5))
	car.pose(run,clock,1.)
	last = car.global_position
	heading = -car.global_basis.z
	cut()

func next_camera() -> void:
	choice = (choice+1)%NAMES.size()
	cut()

func clear_view(from: Vector3,to: Vector3) -> bool:
	for i in range(1,12):
		var p := from.lerp(to,i/12.)
		if World.height_at(p.x,p.z)>p.y: return false
	return true

func find_stand() -> bool:
	var ahead := s+clampf(car.speed*2.5,26.,78.)
	var road := Track.pos_at(ahead)
	side = -side
	for rise: float in [1.25,2.3,3.8]:
		for right: float in [9.*side,-9.*side,13.*side,-13.*side]:
			var p := Track.pose_at(ahead,right).origin
			var ground := World.height_at(p.x,p.z)
			if World.is_water(p.x,p.z) or absf(ground-road.y)>4.: continue
			p.y = ground+rise
			if clear_view(p,car.global_position+Vector3.UP*.4) and clear_view(p,Track.pos_at((s+ahead)*.5)+Vector3.UP):
				stand = p
				return true
	return false

func cut() -> void:
	age = 0.
	if choice: shot = choice
	else:
		shot = ORDER[turn%ORDER.size()]
		turn += 1
	if shot==1 and not find_stand(): shot = 5 if choice else 3
	if shot!=1: side = -side
	floor_y = -INF
	var inside := shot==7
	car.model.cabin.mesh = car.model.interior if inside else car.model.exterior

func aim(at: Vector3,look: Vector3,angle: float,clearance: float,dt: float) -> void:
	# Follow the ground gently, so a moving camera does not shake over every ripple.
	var ground := maxf(World.height_at(at.x,at.z),World.water_y(at.x,at.z))+clearance
	floor_y = ground if floor_y==-INF else maxf(lerpf(floor_y,ground,1.-exp(-dt*7.)),ground-.18)
	at.y = maxf(at.y,floor_y)
	eye.fov = angle
	eye.look_at_from_position(at,look)

func _process(dt: float) -> void:
	if run==null or finished(): return
	clock += dt
	# A recovery holds the car still for its five seconds. Viewers do not need to sit through that.
	var i := floori(clock*15.)
	while i>8 and i+8<length*15. and car.place_at(run,i).distance_to(car.place_at(run,i+6))<.02:
		i += 1
		clock += 1./15.
	clock = minf(clock,length)
	car.pose(run,clock,dt)
	s = run.frames.decode_float(floori(clock*15.)*run.STRIDE+24)
	var p := car.global_position
	if p.distance_to(last)>8.:
		if change_shot.is_valid(): change_shot.call(true)
		else: cut()
	last = p
	age += dt
	var forward := -car.global_basis.z
	forward.y = 0.
	if forward.length()>.2: heading = heading.lerp(forward.normalized(),1.-exp(-dt*4.)).normalized()
	var right := heading.cross(Vector3.UP)
	var done := age>5.5
	if shot==1:
		var gone := (p-stand).dot(heading)
		done = age>11. or gone>24.
		if age>1. and not done and not clear_view(stand,p+Vector3.UP*.9): done = true
	if done and (choice==0 or shot==1 or choice==1):
		if change_shot.is_valid(): change_shot.call(false)
		else: cut()
	match shot:
		1:
			var distance := stand.distance_to(p)
			eye.fov = clampf(rad_to_deg(2.*atan(2.9/distance)),13.,58.)
			eye.look_at_from_position(stand,p+Vector3.UP*.15)
		2: aim(p+heading*6.3+right*side*1.1,p+Vector3.UP*.12,40.,.42,dt)
		3: aim(p+right*side*5.6+heading*(.9-age*.3),p+Vector3.UP*.08,44.,.62,dt)
		4:
			var t := car.global_transform
			eye.fov = 52.
			eye.look_at_from_position(t*Vector3(side*(car.model.width+1.05),-.22,-car.model.axle+1.5),t*Vector3(side*car.model.width,-.24,-car.model.axle-.25),t.basis.y)
			var ground := World.height_at(eye.global_position.x,eye.global_position.z)+.16
			eye.global_position.y = maxf(eye.global_position.y,ground)
		5: aim(p-heading*4.9+right*side*.7,p+Vector3.UP*.2+heading*2.,50.,.72,dt)
		6: aim(p-heading*(15.-age*.6)+right*side*(5.+age*.6)+Vector3.UP*8.4,p+heading*5.,46.,3.,dt)
		7:
			eye.fov = CarCamera.ONBOARD_FOV
			eye.global_transform = car.global_transform*CarCamera.ONBOARD
	# The microphone is with the camera.
	var bus := AudioServer.get_bus_index(car.get_child(2).bus)
	if bus>=0: AudioServer.set_bus_volume_db(bus,-4.-clampf(eye.global_position.distance_to(p)*.34,0.,20.))
