extends RefCounted
## One driver per grid slot. Shared plan at every second baked track point.
const NAMES := ["Tserin","Shafal","Rongzin","Nayal","Zarmin"]
const INTERVAL := 6 # stagger one decision per 60 Hz tick

class Plan:
	var speed := PackedFloat32Array()
	var small := PackedFloat32Array()
	var line := PackedFloat32Array()
	var stride := 0.
	var grip := 1.

	func build(c: RallyCar) -> void:
		stride=Track.step*2.
		grip=c.ground_grip()
		var n := Track.points.size() >> 1
		var corner := (Settings.RIVAL_CORNER+Settings.DRIVE_ICE_CORNER*Weather.snow)*grip
		for i in n:
			var j := i*2
			var k := Track.curvature[j]
			var sand := Track.sand[j]
			var bend := (k*2.+Track.curvature[posmod(j-6,n*2)]+Track.curvature[(j+6)%(n*2)])*.25
			line.append(clampf(bend*55.,-1.,1.)*Settings.RIVAL_APEX*(1.-sand*Settings.RIVAL_SAND))
			speed.append(minf(Settings.DRIVE_CRUISE,sqrt(corner/maxf(.001,absf(k))))*(1.-sand*Settings.RIVAL_SAND))
		small=speed.duplicate()
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://world_data/rally.json"))
		for mark in data.get("jumps",c.jump_marks()):
			var crest: float=mark.s if mark is Dictionary else mark
			for j in range(floori((crest-Settings.DRIVE_MARGIN*Settings.DRIVE_JUMP)/stride),ceili((crest+Settings.DRIVE_RUNOUT)/stride)):
				var i := posmod(j,n)
				speed[i]=minf(speed[i],Settings.DRIVE_JUMP)
				small[i]=minf(small[i],Settings.DRIVE_SHORT_JUMP)
		_braking(speed)
		_braking(small)

	func _braking(values: PackedFloat32Array) -> void:
		# v^2 = u^2 + 2as. Extend across the seam before the backward pass.
		var n := values.size()
		var step := 2.*Settings.RIVAL_DECEL*grip*stride
		for j in range(n+ceili(Settings.DRIVE_PLAN/stride),-1,-1):
			var v := values[(j+1)%n]
			values[j%n]=minf(values[j%n],sqrt(v*v+step))

var car: RallyCar
var plan: Plan
var driver := ""
var number := 0
var slot := 0
var spec_index := 0
var completed := 0
var gate := 1
var progress := 0.
var previous := Vector3.ZERO
var lap_start := 0.
var best := 0.
var total := 0.
var penalty := 0
var stalled := 0.
var trouble := 0.
var anchor := 0.
var pace := 1.
var aggression := 0.
var mistakes := 0.
var side := 0.
var target := 0.
var lane := 0.
var desired := 0.
var limit := INF
var passing: RallyCar
var pass_side := 0.
var error := -1
var duration := 0.
var next_error := INF
var rng := RandomNumberGenerator.new()
var top := 0.
var phase := 0
var assist := false

func reset(grid_s: float,offset: float,level: int) -> void:
	completed=0
	gate=1
	progress=grid_s
	anchor=progress
	previous=car.global_position
	lap_start=0.
	best=0.
	total=0.
	penalty=0
	stalled=0.
	trouble=0.
	passing=null
	lane=offset
	desired=lane
	limit=INF
	error=-1
	duration=0.
	phase=slot
	top=float(car.spec[8])/3.6
	target=top
	var tuning: Dictionary=Settings.DIFFICULTY[level]
	aggression=1. if assist else tuning.aggression
	pace=float(tuning.pace)*(1.+float(Settings.RIVAL_STYLE[slot])*Settings.RIVAL_SPREAD) if not assist else 1.
	mistakes=0. if assist else tuning.mistakes
	side=0. if assist else float(Settings.RIVAL_LANES[slot])*Settings.RIVAL_OFFSET
	rng.seed=4723+slot
	next_error=_interval()
	if assist:
		car.pilot_offset=lane
		car.pilot_limit=INF
	else:
		car.command=Vector3(0,1,0)
		car.detail=0

func _interval() -> float:
	return Track.length*rng.randf_range(.5,1.5)/mistakes if mistakes>0. else INF

func distance() -> float:
	return completed*Track.length+progress

func done() -> bool:
	return total>0. or car.damage.broken

func _gap(other: RallyCar) -> float:
	return wrapf(other.s-car.s,-Track.length*.5,Track.length*.5)

# Reject occupied corridors, including traffic coming up from behind.
func _room(at: float,traffic: Array,lead: RallyCar) -> float:
	if absf(at)>Settings.RIVAL_SHOULDER: return -INF
	var score := -absf(at)*.3-absf(at-car.road_side)
	for other: RallyCar in traffic:
		if other==car or other==lead: continue
		var gap := _gap(other)
		if gap < -Settings.RIVAL_MERGE or gap>_gap(lead)+Settings.RIVAL_MERGE: continue
		var clearance := absf(other.road_side-at)
		if clearance<Settings.RIVAL_SPACE*.85: return -INF
		score+=minf(clearance,Settings.RIVAL_SPACE*2.)
	return score

func _traffic(traffic: Array,v: float) -> void:
	limit=INF
	var nearest := maxf(Settings.RIVAL_MERGE,v*Settings.RIVAL_PASS)
	var lead: RallyCar
	var left_edge := -Settings.RIVAL_SHOULDER
	var right_edge := Settings.RIVAL_SHOULDER
	var pos := car.global_position
	var tangent := Track.dir_at(car.s)
	var across := Vector3(-tangent.z,0.,tangent.x)
	if passing and _gap(passing) < -Settings.RIVAL_MERGE: passing=null
	if passing and _gap(passing)>nearest*2.: passing=null
	for other: RallyCar in traffic:
		if other==car: continue
		var gap := _gap(other)
		if gap < -Settings.RIVAL_MERGE or gap>maxf(nearest,Settings.DRIVE_PLAN): continue
		var delta := other.road_side-car.road_side
		var separation := absf(delta)
		if absf(gap)<Settings.RIVAL_MERGE and separation>car.half.x+other.half.x:
			if delta>0.: right_edge=minf(right_edge,other.road_side-Settings.RIVAL_SPACE)
			else: left_edge=maxf(left_edge,other.road_side+Settings.RIVAL_SPACE)
		if gap<=0.: continue
		var speed := maxf(0.,other.linear_velocity.dot(tangent))
		var closing := maxf(0.,v-speed)
		var room := gap-car.half.y-other.half.y
		var headway := Settings.RIVAL_FOLLOW*(1.2-aggression*.5)
		var danger := closing*closing/(2.*Settings.RIVAL_DECEL*plan.grip)+closing*headway
		var overlap := separation<car.half.x+other.half.x+Settings.RIVAL_BUFFER
		if overlap and (room<danger or room<v*headway):
			limit=minf(limit,maxf(0.,speed+(room-maxf(danger,v*headway))*.85))
		if gap>nearest and room>danger+v*headway: continue
		if separation>Settings.RIVAL_SPACE or (speed>v and speed>2.): continue
		if not lead or gap<_gap(lead): lead=other
	if not passing and lead and (v>2. or lead.linear_velocity.length()<.5):
		var left := lead.road_side-Settings.RIVAL_SPACE
		var right := lead.road_side+Settings.RIVAL_SPACE
		var a := _room(left,traffic,lead)
		var b := _room(right,traffic,lead)
		if maxf(a,b)>-INF:
			passing=lead
			pass_side=-1. if a>b or (a==b and side<0.) else 1.
	if passing:
		var at := passing.road_side+pass_side*Settings.RIVAL_SPACE
		if _room(at,traffic,passing)>-INF:
			desired=at
		else:
			passing=null
	if left_edge<=right_edge: desired=clampf(desired,left_edge,right_edge)
	else: desired=car.road_side
	# Road clearance is guaranteed by the bake. Check the shoulder when using it.
	if maxf(absf(desired),absf(car.road_side))>Track.half_width-1.:
		var look := maxf(Settings.RIVAL_MERGE,v*Settings.RIVAL_PASS)
		for stone in World.rocks_near(pos.x,pos.z,look+Track.half_width):
			var delta := Vector3(stone.x-pos.x,0.,stone.z-pos.z)
			if delta.dot(tangent)<0.: continue
			var x := car.road_side+delta.dot(across)
			var width := stone.y+Settings.RIVAL_ROCK
			if absf(x-desired)<width:
				desired=x-signf(x)*width
				if absf(x-car.road_side)<width: limit=minf(limit,v*Settings.RIVAL_LIFT)
	desired=clampf(desired,-Settings.RIVAL_SHOULDER,Settings.RIVAL_SHOULDER)

func update_detail(eye: Vector3) -> void:
	var d := eye.distance_to(car.global_position)
	var near := Settings.RIVAL_DETAIL
	var far := Settings.RIVAL_FAR
	# Keep the current mesh in the transition band.
	if car.detail==0: near*=1.1
	if car.detail<2: far*=1.1
	car.detail=0 if d<near else (1 if d<far else 2)
	car.model.set_detail(car.detail)

func decide(traffic: Array,player_distance: float,eye: Vector3,v: float) -> void:
	var ahead := Settings.DRIVE_PREVIEW+v*Settings.DRIVE_LOOK
	var station := car.s+ahead
	var i := int(fposmod(station,Track.length)/plan.stride)
	desired=side
	if not assist:
		update_detail(eye)
		var curve := plan.line[i]
		desired+=curve
		var j := int(fposmod(car.s+v*Settings.DRIVE_MARGIN,Track.length)/plan.stride)
		var profile: PackedFloat32Array=plan.small if car.id==&"compact" else plan.speed
		var band := clampf(Settings.RIVAL_BAND,0.,.04)*clampf((player_distance-distance())/Settings.RIVAL_GAP,-1.,1.)
		var here := int(car.s/plan.stride)%profile.size()
		target=minf(profile[here],profile[j])*pace*(1.+band)
		if distance()>=next_error:
			next_error+=_interval()
			duration=Settings.RIVAL_ERROR
			error=rng.randi_range(0,3)
		if duration>0.:
			match error:
				0: target+=Settings.RIVAL_LATE
				1: desired-=signf(curve if absf(curve)>.1 else side)*Settings.RIVAL_WIDE
				2,3: target*=Settings.RIVAL_LIFT
		else: error=-1
		if absf(car.road_side)>Settings.RIVAL_SHOULDER: target*=Settings.RIVAL_LIFT
	_traffic(traffic,v)

func drive(dt: float,traffic: Array,player_distance: float,eye: Vector3) -> void:
	var v := maxf(0.,-car.global_basis.z.dot(car.linear_velocity))
	duration-=dt
	if phase==0: decide(traffic,player_distance,eye,v)
	phase=(phase+1)%INTERVAL
	lane=move_toward(lane,desired,Settings.RIVAL_CHANGE*dt)
	if assist:
		car.pilot_offset=lane
		car.pilot_limit=limit
		return
	var at := car.s+Settings.DRIVE_PREVIEW+v*Settings.DRIVE_LOOK
	var dir := Track.dir_at(at)
	var aim := Track.pos_at(at)+Vector3(-dir.z,0.,dir.x)*lane
	var delta := car.global_basis.transposed()*(aim-car.global_position)
	var turn := clampf(atan2(delta.x,-delta.z)*Settings.DRIVE_AIM/car.steer_angle,-1.,1.)
	var goal := minf(minf(top,target),limit)
	var brake := clampf((v-goal)*Settings.DRIVE_PILOT_BRAKE,0.,1.)
	if error==3 and absf(turn)>Settings.DRIFT_TRIGGER: brake=maxf(brake,Settings.RIVAL_SLIDE)
	var gas := clampf((goal-v)*Settings.DRIVE_PILOT_GAS,0.,1.) if brake==0. else 0.
	# Keep full-lock corrections below the powered donut trigger.
	if absf(turn)>Settings.DRIFT_DONUT_KEY and v<Settings.DRIFT_DONUT_HIGH:
		gas=minf(gas,Settings.DRIFT_DONUT_KEY)
	car.command=Vector3(turn,gas,brake)
