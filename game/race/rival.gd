extends RefCounted
## One driver per grid slot. Shared plan at every second baked track point.
# After changing names or order run python tools/cars/livery.py --crews-only and update test_names.gd.
const NAMES := ["Tserin","Shafal","Rongzin","Nayal","Zarmin"]
const INTERVAL := 6 # stagger one decision per 60 Hz tick

class Plan:
	var speed := PackedFloat32Array()
	var small := PackedFloat32Array()
	var line := PackedFloat32Array()
	var push := PackedFloat32Array()
	var stride := 0.
	var grip := 1.
	var corner := 0.
	var decel := 0.
	var peak := 0.

	func build(c: RallyCar) -> void:
		stride=Track.step*2.
		grip=c.ground_grip()
		var n := Track.points.size() >> 1
		push.resize(n)
		push.fill(INF)
		corner=(Settings.RIVAL_CORNER+Settings.DRIVE_ICE_CORNER*Weather.snow)*grip
		decel=Settings.RIVAL_DECEL*grip
		if World.deosai:
			corner=(Settings.MAP_CORNER+Settings.DRIVE_ICE_CORNER*Weather.snow)*grip
			decel=Settings.MAP_STOP*grip
			var safe := Track.speed_plan(grip)
			for i in n:
				line.append(clampf(Track.curvature[i*2]*55.,-1.,1.)*Settings.MAP_APEX)
				speed.append(minf(safe[i*2],safe[i*2+1]))
			small=speed.duplicate()
			_measure(speed)
			return
		for i in n:
			var j := i*2
			var k := Track.curvature[j]
			var sand := Track.sand[j]
			var bend := (k*2.+Track.curvature[posmod(j-6,n*2)]+Track.curvature[(j+6)%(n*2)])*.25
			line.append(clampf(bend*55.,-1.,1.)*Settings.RIVAL_APEX*(1.-sand*Settings.RIVAL_SAND))
			speed.append(minf(Settings.DRIVE_CRUISE,sqrt(corner/maxf(.001,absf(k))))*(1.-sand*Settings.RIVAL_SAND))
		small=speed.duplicate()
		for mark in Track.baked_jumps+[World.map_data.tight_crest]:
			var crest: float=mark.s if mark is Dictionary else mark
			var cap := Settings.DRIVE_TIGHT_JUMP if crest==World.map_data.tight_crest else Settings.DRIVE_JUMP
			for j in range(floori((crest-Settings.DRIVE_MARGIN*cap)/stride),ceili((crest+Settings.DRIVE_RUNOUT)/stride)):
				var i := posmod(j,n)
				speed[i]=minf(speed[i],cap)
				small[i]=minf(small[i],minf(cap,Settings.DRIVE_SHORT_JUMP))
			for j in range(floori((crest-Settings.RIVAL_LANDING.x)/stride),ceili((crest+Settings.RIVAL_LANDING.y)/stride)):
				push[posmod(j,n)]=Settings.RIVAL_CREST
		_braking(speed)
		_braking(small)
		_measure(speed)
		_measure(small)

	# Turning and slowing share the same grip. Measure once per grid,
	# including the transition between consecutive gravel speed limits.
	func _measure(values: PackedFloat32Array) -> void:
		var scrub := Settings.DRIVE_SCRUB-Settings.DRIVE_WET_SCRUB*Weather.wetness-Settings.DRIVE_ICE_SCRUB*Weather.snow
		for i in values.size():
			var v := values[i]
			var u := values[(i+1)%values.size()]
			var brake := maxf(0.,v*v-u*u)/(2.*stride*scrub)
			peak=maxf(peak,Vector2(v*v*Track.curvature[i*2],brake).length())

	func _braking(values: PackedFloat32Array) -> void:
		# v^2 = u^2 + 2as. Extend across the seam before the backward pass.
		var n := values.size()
		var step := 2.*decel*stride
		for j in range(n+ceili(Settings.DRIVE_PLAN/stride),-1,-1):
			var v := values[(j+1)%n]
			var i := j%n
			var budget := step
			if Weather.snow>0.:
				# A bend still uses part of the friction circle during braking.
				var turn := minf(1.,(v*v+step)*absf(Track.curvature[i*2])/corner)
				budget*=sqrt(1.-Settings.RIVAL_ICE_RESERVE*turn*turn)
			values[i]=minf(values[i],sqrt(v*v+budget))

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
var retired := false
var penalty := 0
var stalled := 0.
var trouble := 0.
var anchor := 0.
var pace := 1.
var pace_cap := INF
var stopping := 0.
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
var shoulder := Settings.RIVAL_SHOULDER
var clearance := Settings.RIVAL_SPACE

enum { RACING, BLOCK, SWIPE, RAM }
var move := RACING
var remaining := 0.
var rest := 0.
var cover := 0.
var blocks := 0
var moves := 0
var opponent: RallyCar
var can_attack := false
var hunting := false
var chase := 0.

func reset(grid_s: float,offset: float,level: int,race_seed := 4723) -> void:
	completed=0
	gate=1
	progress=grid_s
	anchor=progress
	previous=car.global_position
	lap_start=0.
	best=0.
	total=0.
	retired=false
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
	chase=tuning.chase
	if not assist: car.extra_grip=tuning.grip
	var share: float=tuning.snow_pace if Weather.snow>0. else tuning.pace
	if World.deosai:
		share=Settings.MAP_WET_PACE[level] if Weather.wetness>0. or Weather.snow>0. else Settings.MAP_PACE[level]
		shoulder=Track.half_width-Settings.MAP_EDGE
		clearance=Settings.MAP_PASS
	pace=share*(1.+float(Settings.RIVAL_STYLE[slot])*Settings.RIVAL_SPREAD) if not assist else 1.
	pace_cap=INF
	stopping=plan.decel
	if not assist:
		# Scaling the speeds by k scales both v²/r and the backwards braking
		# step by k². Bound the combined driver and catch-up factor per chassis.
		var traction := 9.81*car.ground_grip()*float(car.spec[6])*Settings.DRIVE_MU*car.extra_grip
		var lateral := Settings.RIVAL_ICE_TURN if Weather.snow>0. else (Settings.RIVAL_WET_TURN if Weather.wetness>0. else 1.)
		var scrub := Settings.DRIVE_SCRUB-Settings.DRIVE_WET_SCRUB*Weather.wetness-Settings.DRIVE_ICE_SCRUB*Weather.snow
		var braking := traction*scrub+Settings.DRIVE_ROLL
		stopping=minf(stopping,braking)
		pace_cap=sqrt(minf(traction/plan.peak,minf(traction*lateral/plan.corner,braking/plan.decel)))
	mistakes=0. if assist else tuning.mistakes
	side=0. if assist else float(Settings.RIVAL_LANES[slot])*Settings.RIVAL_OFFSET
	move=RACING
	remaining=0.
	rest=0.
	blocks=0
	moves=0
	opponent=null
	can_attack=false
	hunting=false
	rng.seed=race_seed*7+slot
	if not assist: pace*=1.+rng.randf_range(-Settings.RIVAL_VARIATION,Settings.RIVAL_VARIATION)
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
	if absf(at)>shoulder: return -INF
	var score := -absf(at)*.3-absf(at-car.road_side)
	for other: RallyCar in traffic:
		if other==car or other==lead or not other.visible: continue
		var gap := _gap(other)
		if gap < -Settings.RIVAL_MERGE or gap>_gap(lead)+Settings.RIVAL_MERGE: continue
		var space := absf(other.road_side-at)
		if space<clearance*.85: return -INF
		score+=minf(space,clearance*2.)
	return score

func disengage() -> void:
	if move==RACING: return
	move=RACING
	rest=Settings.RIVAL_DUEL_REST/aggression
	remaining=0.
	desired=side
	limit=INF

# A single committed move. Changing sides in response to a feint costs
# another opportunity, and each lap has a limited number of blocks.
func _duel(v: float) -> void:
	if not opponent or not can_attack or rest>0.: return
	var gap := _gap(opponent)
	var delta := car.road_side-opponent.road_side
	var speed := opponent.linear_velocity.dot(Track.dir_at(opponent.s))
	var closing := v-speed
	var reach := car.half.y+opponent.half.y
	if v<Settings.RIVAL_DUEL_SPEED or speed<Settings.RIVAL_DUEL_SPEED or absf(gap)>Settings.RIVAL_DUEL_GAP or absf(closing)>Settings.RIVAL_DUEL_CLOSE:
		disengage()
		return
	if move==RACING:
		var choice := RACING
		if gap < -reach and closing<.5 and blocks<ceili(aggression*2.):
			choice=BLOCK
		elif absf(gap)<reach and absf(delta)<clearance+1.:
			choice=SWIPE
		elif gap>=reach and closing>.5 and gap-reach<closing*Settings.RIVAL_DUEL_TIME+car.half.y:
			choice=RAM
		if choice==RACING: return
		var odds: Vector3=Settings.RIVAL_DUEL_ODDS[slot]
		if rng.randf()>odds[choice-1]*aggression*aggression:
			rest=1.
			return
		move=choice
		moves+=1
		remaining=Settings.RIVAL_DUEL_TIME
		passing=null
		cover=opponent.road_side
		if move==BLOCK: blocks+=1
		if move==RAM:
			var bend := Track.curvature_at(car.s+v*Settings.RIVAL_DUEL_TIME)
			var inside := signf(bend) if absf(bend)>.003 else signf(delta)
			cover+=inside*opponent.half.x
	if move==SWIPE:
		desired=opponent.road_side-signf(delta)*car.half.x*aggression
		limit=minf(limit,speed+1.)
	else: desired=cover
	if move==RAM: limit=minf(limit,speed+Settings.RIVAL_DUEL_CLOSE)

func _traffic(traffic: Array,v: float) -> void:
	limit=INF
	_duel(v)
	var nearest := maxf(Settings.RIVAL_MERGE,v*Settings.RIVAL_PASS)
	var lead: RallyCar
	var left_edge := -shoulder
	var right_edge := shoulder
	var pos := car.global_position
	var tangent := Track.dir_at(car.s)
	var across := Vector3(-tangent.z,0.,tangent.x)
	if passing and (not passing.visible or _gap(passing) < -Settings.RIVAL_MERGE): passing=null
	if passing and _gap(passing)>nearest*2.: passing=null
	for other: RallyCar in traffic:
		if other==car or not other.visible or (move!=RACING and other==opponent): continue
		var gap := _gap(other)
		if gap < -Settings.RIVAL_MERGE or gap>maxf(nearest,Settings.DRIVE_PLAN): continue
		var delta := other.road_side-car.road_side
		var separation := absf(delta)
		if absf(gap)<Settings.RIVAL_MERGE and separation>car.half.x+other.half.x:
			if delta>0.: right_edge=minf(right_edge,other.road_side-clearance)
			else: left_edge=maxf(left_edge,other.road_side+clearance)
		if gap<=0.: continue
		var speed := maxf(0.,other.linear_velocity.dot(tangent))
		var closing := maxf(0.,v-speed)
		var room := gap-car.half.y-other.half.y
		var headway := Settings.RIVAL_FOLLOW*(1.2-aggression*.5)
		if World.deosai: headway+=Settings.MAP_HEADWAY
		var danger := closing*closing/(2.*stopping)+closing*headway
		var overlap := separation<car.half.x+other.half.x+Settings.RIVAL_BUFFER
		if overlap and (room<danger or room<v*headway):
			limit=minf(limit,maxf(0.,speed+(room-maxf(danger,v*headway))*.85))
		if gap>nearest and room>danger+v*headway: continue
		if separation>clearance or (speed>v and speed>2.): continue
		if not lead or gap<_gap(lead): lead=other
	var room_to_pass := not World.deosai or Track.passable[Track.index(car.s)]!=0 or (lead!=null and lead.linear_velocity.length()<.5)
	if move==RACING and room_to_pass and not passing and lead and (v>2. or lead.linear_velocity.length()<.5):
		var left := lead.road_side-clearance
		var right := lead.road_side+clearance
		var a := _room(left,traffic,lead)
		var b := _room(right,traffic,lead)
		if maxf(a,b)>-INF:
			passing=lead
			pass_side=-1. if a>b or (a==b and side<0.) else 1.
	if passing:
		var at := passing.road_side+pass_side*clearance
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
	desired=clampf(desired,-shoulder,shoulder)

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
	var ahead := Track.preview(v)
	var station := car.s+ahead
	var i := int(fposmod(station,Track.length)/plan.stride)
	desired=side
	if not assist:
		update_detail(eye)
		var curve := plan.line[i]
		if World.deosai and Track.passable[i*2]==0: desired*=.5
		desired+=curve
		if Weather.snow>0.: desired*=Settings.RIVAL_ICE_LINE
		var look := fposmod(car.s+v*Settings.DRIVE_MARGIN,Track.length)/plan.stride
		var j := int(look)
		var profile: PackedFloat32Array=plan.small if car.id==&"compact" else plan.speed
		var adjust := chase
		if Weather.snow>0.: adjust=minf(adjust,Settings.RIVAL_ICE_BAND)
		var gap := player_distance-distance()
		var band := adjust*clampf(gap/Settings.RIVAL_CHASE,0.,1.)
		# A threatened leader defends. Only a hunter eases off to meet the player.
		band+=Settings.RIVAL_DEFEND*aggression*(1.-smoothstep(0.,Settings.RIVAL_GAP,absf(gap)))
		if hunting: band-=Settings.RIVAL_HUNT*smoothstep(Settings.RIVAL_HUNT_NEAR,Settings.RIVAL_HUNT_FAR,-gap)
		var here := int(car.s/plan.stride)%profile.size()
		var planned := minf(profile[here],profile[j])
		if Weather.snow>0.:
			# Avoid a brake pulse as the preview moves between four-metre samples.
			var at := car.s/plan.stride
			planned=minf(lerpf(profile[here],profile[(here+1)%profile.size()],at-floorf(at)),
				lerpf(profile[j],profile[(j+1)%profile.size()],look-j))
		target=planned*minf(pace*(1.+band),minf(plan.push[here],plan.push[j]))
		if distance()>=next_error:
			next_error+=_interval()
			duration=Settings.RIVAL_ERROR
			error=rng.randi_range(0,3)
		if duration>0. and (not World.deosai or Track.passable[i*2]!=0):
			match error:
				0: target+=Settings.RIVAL_LATE
				1: desired-=signf(curve if absf(curve)>.1 else side)*Settings.RIVAL_WIDE
				2,3: target*=Settings.RIVAL_LIFT
		else: error=-1
		if pace_cap<INF:
			var surface_limit := sqrt(1.-Settings.DRIVE_SAND_LOSS*car.surface)
			target=minf(target,planned*pace_cap*surface_limit)
		if absf(car.road_side)>shoulder: target*=Settings.RIVAL_LIFT
	_traffic(traffic,v)

func drive(dt: float,traffic: Array,player_distance: float,eye: Vector3) -> void:
	var v := maxf(0.,-car.global_basis.z.dot(car.linear_velocity))
	duration-=dt
	rest-=dt
	remaining-=dt
	if move!=RACING and (remaining<=0. or not can_attack): disengage()
	if phase==0: decide(traffic,player_distance,eye,v)
	phase=(phase+1)%INTERVAL
	var change := Settings.RIVAL_ICE_CHANGE if Weather.snow>0. else Settings.RIVAL_CHANGE
	if move!=RACING and Weather.snow==0.: change=Settings.RIVAL_DUEL_RATE
	lane=move_toward(lane,desired,change*dt)
	if assist:
		car.pilot_offset=lane
		car.pilot_limit=limit
		return
	var at := car.s+Track.preview(v)
	var dir := Track.dir_at(at)
	var aim := Track.pos_at(at)+Vector3(-dir.z,0.,dir.x)*lane
	var delta := car.global_basis.transposed()*(aim-car.global_position)
	var turn := clampf(atan2(delta.x,-delta.z)*Settings.DRIVE_AIM/car.steer_angle,-1.,1.)
	if not car.on_ground: turn=0. # land with straight wheels
	var goal := minf(minf(top,target),limit)
	var brake := clampf((v-goal)*Settings.DRIVE_PILOT_BRAKE,0.,1.)
	if error==3 and absf(turn)>Settings.DRIFT_TRIGGER: brake=maxf(brake,Settings.RIVAL_SLIDE)
	# Ease off once steering loads the front tyres. Always honour traffic braking.
	if Weather.snow>0. and limit>=target and error!=3:
		brake=minf(brake,lerpf(1.,Settings.RIVAL_ICE_BRAKE,smoothstep(0.,Settings.DRIFT_TRIGGER,absf(turn))))
	var gas := clampf((goal-v)*Settings.DRIVE_PILOT_GAS,0.,1.) if brake==0. else 0.
	# Keep full-lock corrections below the powered donut trigger.
	if absf(turn)>Settings.DRIFT_DONUT_KEY and v<Settings.DRIFT_DONUT_HIGH:
		gas=minf(gas,Settings.DRIFT_DONUT_KEY)
	car.command=Vector3(turn,gas,brake)
