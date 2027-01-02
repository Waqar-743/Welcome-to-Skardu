extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	var world := root.get_node("World")
	var alpine: bool = world.deosai
	if "--map=deosai" in OS.get_cmdline_user_args() and not alpine:
		push_error("Deosai not installed")
		quit(1)
		return
	var scene = load("res://vehicles/rally_car.tscn")
	var failed := not _keys()
	# Keep 1/60 s integration and batch many ticks per rendered frame.
	Engine.physics_ticks_per_second = 6000
	Engine.max_physics_steps_per_frame = 512
	Engine.time_scale = 100
	Engine.max_fps = 60
	var dry_time := 0.
	var straight := _longest_straight(track)
	if "--laps-only" not in OS.get_cmdline_user_args():
		var windows := {"clear": Vector2(15,20),"rain": Vector2(19,25),"snow": Vector2(29,40)}
		if alpine:
			windows={"clear":Vector2(16,22),"rain":Vector2(20,29),"snow":Vector2(32,46)}
		for mode in windows:
			weather.set_mode(mode)
			for car in load("res://vehicles/rally_car.gd").list():
				var c = scene.instantiate()
				c.setup(car.id)
				root.add_child(c)
				c.place(track.pose_at(world.map_data.crests[0]))
				for i in 90: await physics_frame
				var parked: Vector3 = c.position
				for i in 120: await physics_frame
				var drift := parked.distance_to(c.position)
				# Deosai climbs 84 m after the line. Keep acceleration and braking on its level start straight.
				c.place(track.pose_at(track.length-80. if alpine else 0.))
				c.controls_enabled = true
				Input.action_press("accelerate")
				var ticks := 0
				while c.speed_kmh()<60 and ticks<(900 if alpine else 660):
					ticks+=1
					await physics_frame
				Input.action_release("accelerate")
				c.manual = true
				Input.action_press("brake")
				var p: Vector3 = c.position
				for i in 500:
					await physics_frame
					if c.speed_kmh()<1: break
				Input.action_release("brake")
				var distance := p.distance_to(c.position)
				print(car.id," ",mode," drift=",drift," acceleration=",ticks/60.," braking=",distance)
				if ticks<160 or ticks>=(900 if alpine else 660) or drift>.005 or c.speed_kmh()>=1 or distance<windows[mode].x or distance>windows[mode].y:
					failed = true
				c.free()
		weather.set_mode(&"clear")
		var jeep = scene.instantiate()
		jeep.setup(&"jeep")
		root.add_child(jeep)
		var jumps := []
		var hits := []
		jeep.landed.connect(func(strength): jumps.append(strength))
		jeep.hit.connect(func(strength): hits.append(strength))
		var pose: Transform3D = track.pose_at(20)
		jeep.place(pose.translated(Vector3.UP*1.5))
		jeep.controls_enabled = true
		for i in 125: await physics_frame
		print("drop ",jumps," settled ",jeep.speed_kmh())
		if jumps.is_empty() or jumps.max()<3 or not jeep.on_ground or jeep.basis.y.y<.9 or jeep.speed_kmh()>1: failed = true
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(12,4,.6)
		wall.add_child(shape)
		wall.collision_layer = 2
		root.add_child(wall)
		wall.transform = pose.translated_local(Vector3(0,1,-4))
		jeep.place(pose)
		jeep.linear_velocity = -pose.basis.z*(50./3.6)
		await physics_frame
		await physics_frame
		hits.clear()
		var rebound := 0.
		for i in 120:
			await physics_frame
			rebound = maxf(rebound,jeep.speed_kmh())
		print("wall ",hits," rebound ",rebound," offset ",pose.origin.distance_to(jeep.position))
		if hits.is_empty() or hits.max()<5 or rebound>55 or jeep.basis.y.y<.65 or pose.origin.distance_to(jeep.position)>4: failed = true
		wall.free()
		if not (await _impacts(jeep,scene,pose)): failed = true
		if not (await _bends(jeep,track,world.map_data.hairpins if alpine else world.map_data.test_apexes)): failed = true
		if not (await _crests(jeep,track)): failed = true
		jeep.free()
		var quick := "--smoke" in OS.get_cmdline_user_args() or "--lap" in OS.get_cmdline_user_args()
		print("map checks failed=",failed)
		if not (await _handling(scene,track,weather,quick)): failed = true
		if "--smoke" in OS.get_cmdline_user_args() or "--handling" in OS.get_cmdline_user_args():
			print("smoke failed=",failed)
			quit(int(failed))
			return
	for car in load("res://vehicles/rally_car.gd").list():
		for mode in ["clear","rain","snow"]:
			if "--lap" in OS.get_cmdline_user_args() and (car.id!=&"jeep" or mode!="clear"): continue
			weather.set_mode(mode)
			var c = scene.instantiate()
			c.setup(car.id)
			root.add_child(c)
			c.place(track.pose_at(0))
			var ghost = load("res://vehicles/ghost_car.tscn").instantiate()
			ghost.setup(car.id)
			root.add_child(ghost)
			ghost.show_state(c.ghost_state())
			failed = failed or not ghost.transform.is_equal_approx(c.transform)
			ghost.free()
			c.autopilot = true
			c.controls_enabled = true
			var exits := []
			var landings := []
			c.landed.connect(func(strength):
				landings.append(roundi(c.s))
				if "--lap" in OS.get_cmdline_user_args(): print("landing ",roundi(c.s)," ",strength)
			)
			var dist := 0.
			var peak := 0.
			var peak_at := 0.
			var straight_peak := 0.
			var worst := 0.
			var last := 0.
			var ticks := 0
			var start_us := Time.get_ticks_usec()
			var apexes: Array = world.map_data.hairpins if alpine else world.map_data.test_apexes
			var hazards := [false,false,false]
			while ticks<(32400 if alpine else 24000) and dist<track.length:
				await physics_frame
				ticks += 1
				var loc: Dictionary = track.locate(c.position,last)
				dist += wrapf(loc.s-last,-track.length*.5,track.length*.5)
				last = loc.s
				# Log the first powered exit from each of the two tightest corners.
				if alpine:
					if c.ford_depth>0.:
						hazards[0]=true
						if c.wading or c.wet_brakes<=0.: failed=true
					if c.mud: hazards[1]=true
					if c.washboard: hazards[2]=true
				for apex in apexes:
					if last>=apex and last<apex+55 and c.throttle>.45 and (exits.is_empty() or exits[-1].x!=apex):
						exits.append(Vector2i(apex,c.gear))
						if c.gear>4 or c.gear<1: failed = true
				if fposmod(last-straight.x,track.length)<straight.y: straight_peak = maxf(straight_peak,c.speed_kmh())
				if c.speed_kmh()>peak: peak_at = last
				peak = maxf(peak,c.speed_kmh())
				worst = maxf(worst,absf(loc.lateral))
				if worst>7 or c.basis.y.y<.4 or (ticks>240 and c.speed_kmh()<1): break
			var crests := []
			for jump in c.jump_marks():
				var crest: float = jump.s if jump is Dictionary else jump
				for landing in landings:
					if absf(wrapf(landing-crest,-track.length*.5,track.length*.5))<20.:
						crests.append(crest)
						break
			print(car.id," ",mode," s=",dist," time=",ticks/60.," max=",peak," at=",roundi(peak_at)," avg=",dist*216./ticks," straight=",straight_peak," deviation=",worst," exits ",exits," crests ",crests," us ",(Time.get_ticks_usec()-start_us)/ticks)
			if car.id==&"jeep" and mode=="clear":
				dry_time = ticks/60.
				if alpine:
					failed = failed or peak<140. or dry_time<235. or dry_time>290.
				else:
					failed = failed or peak<135. or peak>175. or ticks<9600 or ticks>13200 or crests.size()<2
			if car.id==&"jeep" and mode=="snow" and ticks/60.<dry_time+20: failed = true
			if alpine: print("ford, mud, washboard ",hazards)
			var clean: bool = exits.size()==apexes.size() and dist>=track.length and c.basis.y.y>=.4
			if alpine: clean = clean and worst<=track.half_width and not false in hazards
			else: clean = clean and worst<=7 and ticks<=18000
			failed = failed or not clean
			c.free()
	print("Car failures ",failed)
	quit(int(failed))

# Include the straight across the start line. Use a 333 m minimum radius.
func _longest_straight(track) -> Vector2:
	var result := Vector2.ZERO
	var length := 0.
	for i in track.curvature.size()*2:
		if absf(track.curvature[i%track.curvature.size()])<.003:
			length += track.step
			if length>result.y: result = Vector2(fposmod((i+1)*track.step-length,track.length),length)
		else: length = 0.
	print("longest straight start and length ",result)
	return result

# Use full left/right presses at 10 Hz through the actual tight bends.
func _bends(c,track,apexes: Array) -> bool:
	var ok := true
	for apex: float in apexes:
		var start: Transform3D = track.pose_at(apex-48.)
		c.place(start)
		c.gear = 2
		c.linear_velocity = -start.basis.z*12.
		var worst := 0.
		var peak := 0.
		for tick in 720:
			if tick%6==0:
				var aim: Vector3 = track.pos_at(c.s+12.)-c.position
				var error: float = c.linear_velocity.slide(Vector3.UP).signed_angle_to(aim.slide(Vector3.UP),Vector3.UP)
				for key in ["steer_left","steer_right","accelerate"]: Input.action_release(key)
				if absf(error)>.055: Input.action_press("steer_left" if error>0. else "steer_right")
				if c.speed_kmh()<46.: Input.action_press("accelerate")
			await physics_frame
			peak = maxf(peak,absf(_sideslip(c)))
			worst = maxf(worst,absf(c.road_side))
			if c.drift_side!=0. or c.slip>=Settings.SLIDE_MIN: ok = false
			if c.s>apex+48. or worst>track.half_width: break
		for key in ["steer_left","steer_right","accelerate"]: Input.action_release(key)
		print("key bend ",apex," reached ",c.s," deviation ",worst," beta ",peak)
		if worst>track.half_width or peak>=6. or c.s<apex+48.: ok = false
	return ok

func _crests(c,track) -> bool:
	var ok := true
	for crest: float in track.baked_jumps:
		var start: Transform3D = track.pose_at(crest-15.)
		c.place(start)
		c.gear = 5
		c.linear_velocity = -start.basis.z*(170./3.6)
		var up := 1.
		var air := 0.
		var planted := 0
		for tick in 210:
			await physics_frame
			up = minf(up,c.basis.y.y)
			air = maxf(air,c.air)
			planted = planted+1 if air>Settings.SPRING_AIR and c.on_ground else 0
			if planted>=24: break
		print("fast crest ",crest," air ",air," min up ",up," settled ticks ",planted)
		if not _finite(c) or up<.65 or planted<24: ok = false
	return ok

func _impacts(c,scene,pose: Transform3D) -> bool:
	var ok := true
	c.racing = true
	for obstacle in ["barrier","rock","rival"]:
		var body: Node3D
		if obstacle=="rival":
			var other = scene.instantiate()
			other.setup(&"pickup")
			other.racing = true
			root.add_child(other)
			other.place(pose.translated_local(Vector3(0,0,-8)))
			body = other
		else:
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			if obstacle=="rock":
				var stone := SphereShape3D.new()
				stone.radius = .45
				shape.shape = stone
			else:
				var box := BoxShape3D.new()
				box.size = Vector3(12,4,.12)
				shape.shape = box
			wall.add_child(shape)
			wall.collision_layer = 2
			root.add_child(wall)
			wall.transform = pose.translated_local(Vector3(0,.8,-8))
			body = wall
		c.damage.repair()
		c.place(pose)
		c.gear = 5
		c.linear_velocity = -pose.basis.z*(170./3.6)
		var closest := INF
		for tick in 22:
			await physics_frame
			closest = minf(closest,pose.basis.z.dot(c.position-body.position))
		print("170 km/h ",obstacle," clearance ",closest," health ",c.damage.health)
		if closest<=0. or c.damage.health>=100. or not _finite(c): ok = false
		body.free()
	c.damage.repair()
	c.racing = false
	return ok

func _finite(c) -> bool:
	if not c.transform.is_finite() or not c.linear_velocity.is_finite() or not c.angular_velocity.is_finite(): return false
	if not c.previous_speed.is_finite() or not c.rest_pose.is_finite(): return false
	for value: float in [c.rpm,c.spin,c.s,c.steer,c.throttle,c.brake_amount,c.slip,c.air,c.roughness,c.clutch,c.shift_timer,c.surface,c.sand,c.donut,c.rotation_help,
			c.steer_angle,c.road_angle,c.loose,c.lock_amount,c.flare,c.power_scale,c.grip_scale,c.spring,c.damper,
			c.drift_target,c.drift_exit,c.landing_time,c.landing_loss,c.guidance]:
		if not is_finite(value): return false
	for i in 4:
		if not c.wheel_scrub[i].is_finite(): return false
		if not c.normals[i].is_finite() or not is_finite(c.wheel_speed[i]) or not is_finite(c.travel[i]) or not is_finite(c.wheel_spin[i]): return false
		if not (c.wheel_slip[i]>=0. and c.wheel_slip[i]<=1.): return false
		if not (c.wheel_load[i]>=0. and c.wheel_load[i]<=1.5): return false
		if not (c.wheel_surface[i]>=0. and c.wheel_surface[i]<=1.): return false
	return true

func _key(code: Key,down := true,repeat_key := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	e.echo = repeat_key
	return e

func _keys() -> bool:
	var pad := preload("res://vehicles/controls.gd").new()
	preload("res://vehicles/controls.gd").ensure()
	pad.record(_key(KEY_LEFT))
	pad.record(_key(KEY_RIGHT))
	pad.record(_key(KEY_LEFT,true,true))
	pad.record(_key(KEY_UP))
	pad.record(_key(KEY_DOWN))
	pad.record(_key(KEY_SHIFT))
	var ok := pad.sample()==Vector3(1,0,1) and pad.hand
	pad.record(_key(KEY_RIGHT,false))
	pad.record(_key(KEY_DOWN,false))
	ok = ok and pad.sample()==Vector3(-1,1,0)
	pad.clear_keys()
	pad.record(_key(KEY_RIGHT))
	pad.record(_key(KEY_RIGHT,false))
	pad.record(_key(KEY_SPACE))
	pad.record(_key(KEY_SPACE,false))
	ok = ok and pad.sample()==Vector3.RIGHT and pad.hand
	ok = ok and pad.sample()==Vector3.ZERO and not pad.hand
	print("opposite keys, repeat, focus clear and sub-frame tap ",ok)
	return ok

func _sideslip(c) -> float:
	var local: Vector3 = c.basis.transposed()*c.linear_velocity
	return rad_to_deg(atan2(-local.x,-local.z))

func _start_turn(c,pose: Transform3D) -> bool:
	c.place(pose)
	Input.action_press("accelerate")
	Input.action_press("steer_right")
	var peak := 0.
	var entered := false
	for tick in 90:
		await physics_frame
		if c.speed_kmh()>4.: peak = maxf(peak,absf(_sideslip(c)))
		if c.donut>0. or c.drift_side!=0. or c.slip>=Settings.SLIDE_MIN: entered = true
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	var arc := pose.basis.z.angle_to(c.basis.z.slide(Vector3.UP))
	print(c.id," launch turn beta ",peak," arc ",rad_to_deg(arc))
	return not entered and peak<6. and arc>PI*.25 and _finite(c)

func _key_turn(c,pose: Transform3D,speed: float) -> bool:
	c.place(pose)
	c.gear = clampi(1+int(speed/8.),1,5)
	c.linear_velocity = -pose.basis.z*speed
	Input.action_press("steer_right")
	var peak := 0.
	var yaw := 0.
	var first := 0.
	var entered := false
	for tick in 84:
		await physics_frame
		peak = maxf(peak,absf(_sideslip(c)))
		entered = entered or c.drift_side!=0. or c.donut>0.
		if tick==5: first = -c.angular_velocity.y
		if tick==23: yaw = -c.angular_velocity.y
	Input.action_release("steer_right")
	for tick in 45: await physics_frame
	print(c.id," key m/s ",speed," yaw at .1/.4 s ",first," ",yaw," peak beta ",peak," released yaw ",c.angular_velocity.y)
	return _finite(c) and first>.015 and yaw*speed>3. and peak<6. and not entered and absf(c.angular_velocity.y)<.16

func _turn_trial(c,pose: Transform3D,kmh: int,entry: String,trace: bool) -> bool:
	c.place(pose)
	c.gear = clampi(1+int(kmh/36.),1,5)
	c.linear_velocity = -pose.basis.z*(kmh/3.6)
	var drift := entry=="handbrake"
	var flick := entry=="lift"
	var pedal := "brake" if entry=="brake" else "accelerate"
	Input.action_press(pedal)
	Input.action_press("steer_right")
	if drift: Input.action_press("handbrake")
	var first := -1
	var peak := 0.
	var held := 0.
	var ok := true
	var up := 1.
	var soft: bool = root.get_node("Weather").snow>0.
	for tick in 120:
		if flick and tick==24: Input.action_release(pedal)
		if flick and tick==27:
			Input.action_release("steer_right")
			Input.action_press("steer_left")
		if flick and tick==36: Input.action_press(pedal)
		await physics_frame
		var angle := _sideslip(c)
		up = minf(up,c.basis.y.y)
		if trace and tick%15==14: _trace(c,entry,tick+1)
		if angle>=20. and first<0: first = tick+1
		if tick>=90: held += angle/30.
		peak = maxf(peak,absf(angle))
		if not drift:
			var limit := 9. if soft or c.surface>.5 else 6.
			if c.drift_side!=0. or c.donut>0. or c.slip>=Settings.SLIDE_MIN or absf(angle)>=limit: ok = false
		if pedal=="brake" and c.speed_kmh()<16.: break
	Input.action_release("steer_right")
	Input.action_release("steer_left")
	Input.action_release(pedal)
	Input.action_release("handbrake")
	var loss: float = 1.-c.speed_kmh()/kmh
	if drift:
		ok = first>0 and first<=18 and held>=25. and held<=40. and peak<=55. and c.road_angle<0. and c.slip>=Settings.SLIDE_MIN
		ok = ok and loss>=.10 and loss<=.20
	var recovered := -1
	for tick in 36:
		await physics_frame
		if trace and tick%6==5: _trace(c,entry,121+tick)
		if drift:
			if absf(_sideslip(c))<4. and recovered<0: recovered = tick+1
			if _sideslip(c)<-2.: ok = false
	if drift and (recovered<0 or recovered>30 or absf(_sideslip(c))>4.): ok = false
	if not ok or drift:
		print(c.id," ",entry," ",kmh," peak ",peak," entry ",first," held ",held," loss ",loss," exit ",recovered," min up ",up," ok ",ok)
	return _finite(c) and ok and c.basis.y.y>.85

func _trace(c,entry: String,tick: int) -> void:
	print("TRACE %s %.2f %.1f %.2f %.2f"%[entry,tick/60.,c.speed_kmh(),c.steer,_sideslip(c)])

func _swap(c,pose: Transform3D) -> bool:
	c.place(pose)
	c.gear = 3
	c.linear_velocity = -pose.basis.z*(80./3.6)
	Input.action_press("accelerate")
	Input.action_press("handbrake")
	for i in 24: await physics_frame
	var straight: bool = c.drift_side==0. and absf(_sideslip(c))<1. and c.speed_kmh()<80.
	Input.action_press("steer_right")
	for i in 60: await physics_frame
	var held := _sideslip(c)
	Input.action_release("steer_right")
	Input.action_press("steer_left")
	for i in 10: await physics_frame
	var trim := _sideslip(c)
	var worst := 0.
	for i in 55:
		await physics_frame
		worst = maxf(worst,absf(_sideslip(c)))
	var swapped := _sideslip(c)
	Input.action_release("handbrake")
	for i in 30: await physics_frame
	Input.action_release("steer_left")
	Input.action_release("accelerate")
	print(c.id," straight brake ",straight," held ",held," trim ",trim," swap ",swapped," grip ",_sideslip(c))
	return _finite(c) and straight and trim>0. and trim<held-3. and swapped< -25. and worst<=55. and absf(_sideslip(c))<6.

func _banked_drop(c,pose: Transform3D) -> bool:
	var start := pose.translated(Vector3.UP*.88)
	start.basis = start.basis.rotated(start.basis.z,.42)
	c.place(start)
	c.gear = 3
	c.linear_velocity = -pose.basis.z*17.
	var loss := 0.
	for tick in 90:
		await physics_frame
		loss = maxf(loss,c.landing_loss)
	print(c.id," banked loss ",loss," settled ",c.basis.y.y)
	return _finite(c) and loss>.001 and c.basis.y.y>.95 and c.on_ground

func _air_trim(c,pose: Transform3D,up: bool) -> bool:
	c.place(pose.translated(Vector3.UP*2.))
	c.gear = 3
	c.linear_velocity = -pose.basis.z*17.
	var pedal := "accelerate" if up else "brake"
	var key := "steer_right" if up else "steer_left"
	Input.action_press(pedal)
	Input.action_press(key)
	for tick in 25: await physics_frame
	var pitch: float = -c.basis.z.y
	var yaw: float = -c.angular_velocity.y
	var ok: bool = not c.on_ground and c.travel[0]<=-Settings.SPRING_DROOP+.001
	Input.action_release(pedal)
	Input.action_release(key)
	for tick in 82: await physics_frame
	var sign_key := 1. if up else -1.
	print(c.id," air ",pedal," pitch ",pitch," yaw ",yaw," settled ",c.linear_velocity.y)
	return ok and _finite(c) and pitch*sign_key>.006 and absf(pitch)<.2 and yaw*sign_key>.035 and c.on_ground and c.basis.y.y>.97 and absf(c.linear_velocity.y)<.2

func _spins(c,pose: Transform3D,mode: String,dirt: bool,kmh: float) -> bool:
	c.place(pose)
	c.linear_velocity = -pose.basis.z*(kmh/3.6)
	var key := "steer_left" if kmh>0. else "steer_right"
	Input.action_press(key)
	Input.action_press("handbrake")
	Input.action_press("accelerate")
	var total := 0.
	var first := 0
	var second := 0
	var prior := pose.basis.z
	var up := 1.
	var surface_ok := true
	for tick in 720:
		await physics_frame
		var heading: Vector3 = c.basis.z
		total += prior.signed_angle_to(heading,Vector3.UP)*(1. if kmh>0. else -1.)
		prior = heading
		up = minf(up,c.basis.y.y)
		if tick>60 and (c.surface>.5)!=dirt: surface_ok = false
		if first==0 and total>=TAU: first = tick+1
		if total>=2.*TAU:
			second = tick+1-first
			break
	Input.action_release(key)
	Input.action_release("handbrake")
	Input.action_release("accelerate")
	for tick in 90: await physics_frame
	print(c.id," ",mode," sand=",dirt," start=",kmh," spins ",first/60.," ",second/60.," up ",up," released yaw ",c.angular_velocity.y," km/h ",c.speed_kmh()," correct surface ",surface_ok)
	return _finite(c) and first>=150 and first<=360 and second>=150 and second<=360 and up>.3 and absf(c.angular_velocity.y)<.25 and c.speed_kmh()<3. and surface_ok

func _top(c,pose: Transform3D,dirt: bool) -> float:
	c.place(pose)
	Input.action_press("accelerate")
	var start := 0.
	var wander := 0.
	var times := PackedFloat32Array()
	var ok := true
	for tick in 3240:
		await physics_frame
		if times.size()<3 and c.speed_kmh()>=60.+40.*times.size(): times.append((tick+1)/60.)
		if tick==2939: start = c.speed_kmh()
		wander = maxf(wander,absf(c.road_side-(30. if dirt else 0.)))
		if wander>.25 or c.air>Settings.SPRING_AIR: ok = false
	Input.action_release("accelerate")
	var top: float = c.speed_kmh()
	print(c.id," sand=",dirt," top km/h ",top," gain last 5 s ",top-start," 60/100/140 ",times," wander ",wander," straight ",ok)
	if not _finite(c) or (c.surface>.5)!=dirt or absf(top-start)>1.: return 0.
	if not dirt:
		if times.size()<3 or times[0]<2.8 or times[0]>3.6 or times[1]<6. or times[1]>7.5 or times[2]-times[1]>8.: ok = false
		if top<c.spec[8]*.95 or c.gear!=5: ok = false
		c.place(pose)
		c.gear = 4
		c.manual = true
		c.linear_velocity = -pose.basis.z*(100./3.6)
		Input.action_press("brake")
		var origin: Vector3 = c.position
		for i in 300:
			await physics_frame
			if c.speed_kmh()<1.: break
		Input.action_release("brake")
		c.manual = false
		var distance := origin.distance_to(c.position)
		print(c.id," 100-0 ",distance)
		if distance<40. or distance>50. or c.speed_kmh()>=1.: ok = false
	return top if ok else 0.

func _drop(c,pose: Transform3D) -> bool:
	c.place(pose.translated(Vector3.UP*2.))
	c.gear = 5
	c.linear_velocity = -pose.basis.z*(110./3.6)
	var rest := pose.origin.y+Settings.SPRING_HEIGHT
	var low := 2.
	var rebound := 0.
	var touched := false
	var bounced := false
	var settled := false
	var loss := 0.
	for tick in 150:
		await physics_frame
		var h: float = c.position.y-rest
		low = minf(low,h)
		if h<=0.: touched = true
		if touched:
			rebound = maxf(rebound,h)
			if not c.on_ground: bounced = true
		if tick==85: settled = absf(h)<.04 and absf(c.linear_velocity.y)<.2
		loss = maxf(loss,c.landing_loss)
	print(c.id," 2 m at 110 km/h low ",low," rebound ",rebound," settled ",c.position.y-rest," vy ",c.linear_velocity.y)
	return _finite(c) and touched and low < -.08 and low > -Settings.SPRING_BUMP and rebound<=.06 and settled and not bounced and loss<.001 and c.on_ground and absf(c.position.y-rest)<.04 and absf(c.linear_velocity.y)<.2

func _random_keys(c,pose: Transform3D,slope: int,weather) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37461+slope
	var keys := ["accelerate","brake","steer_left","steer_right","handbrake"]
	var worst := 1.
	var fastest := 0.
	for run in 60:
		weather.set_mode(weather.MODES[run%3])
		c.place(pose)
		var speed := rng.randf_range(0.,40.)
		c.gear = clampi(1+int(speed/8.),1,5)
		c.linear_velocity = -pose.basis.z*speed
		var change := 0
		for tick in 720:
			if tick==change:
				change += rng.randi_range(2,80)
				var turn := rng.randi_range(-1,1)
				var down := [rng.randf()<.65,rng.randf()<.33,turn<0,turn>0,rng.randf()<.16]
				for j in keys.size():
					if down[j]: Input.action_press(keys[j])
					else: Input.action_release(keys[j])
			await physics_frame
			worst = minf(worst,c.basis.y.y)
			fastest = maxf(fastest,c.speed_kmh())
			if worst<=.3 or not _finite(c):
				print(c.id," failed slope=",slope," run=",run," tick=",tick," up=",worst," v=",c.linear_velocity)
				for key in keys: Input.action_release(key)
				return false
		for key in keys: Input.action_release(key)
	print(c.id," 60 x 12 s slope=",slope," min up=",worst," max km/h=",fastest)
	return true

# Temporary straight test strip, using the normal Track and World queries throughout.
func _handling(scene,track,weather,quick: bool) -> bool:
	var world := root.get_node("World")
	var original: PackedFloat32Array = world.fine
	var width: float = track.half_width
	var hazards := [track.fords,track.peat,track.corrugations]
	track.fords = track.fords.duplicate()
	track.peat = track.peat.duplicate()
	track.corrugations = track.corrugations.duplicate()
	for field in [track.fords,track.peat,track.corrugations]: field.fill(0)
	var points: PackedVector3Array = track.points
	var sand: PackedFloat32Array = track.sand
	var surfaces: PackedByteArray = world.surface
	var centre: Vector2 = world.FINE.get_center()
	var line := points.duplicate()
	for i in line.size():
		line[i] = Vector3(centre.x+i*track.step-track.length*.5,0,centre.y)
	track.points = line
	track.sand = sand.duplicate()
	track.sand.fill(0.)
	world.surface = surfaces.duplicate()
	world.surface.fill(3)
	var ok := true
	for slope: int in [0,20]:
		var plane := PackedFloat32Array()
		var row := PackedFloat32Array()
		row.resize(world.FINE_N)
		for z in world.FINE_N:
			row.fill((z*world.FINE_CELL-world.FINE.size.y*.5)*tan(deg_to_rad(slope)))
			plane.append_array(row)
		world.fine = plane
		for car in load("res://vehicles/rally_car.gd").list():
			var c = scene.instantiate()
			c.setup(car.id)
			root.add_child(c)
			c.controls_enabled = true
			var pose: Transform3D = track.pose_at(track.length*.5,30. if slope else 0.)
			if slope==0:
				weather.set_mode(&"clear")
				if not (await _start_turn(c,pose)): ok = false
				for speed: float in [8.,15.,22.,30.]:
					if not (await _key_turn(c,pose,speed)): ok = false
				# Make the strip wide enough for the full arc on one surface.
				track.half_width = 100.
				for mode in ["clear","rain","snow"]:
					weather.set_mode(mode)
					print(c.id," turn trials ",mode)
					for kmh: int in [40,80,120,160]:
						for entry: String in ["power","brake","lift","handbrake"]:
							var trace: bool = mode=="clear" and kmh==80 and c.id==&"jeep" and entry in ["power","handbrake"]
							if not (await _turn_trial(c,pose,kmh,entry,trace)): ok = false
					if not (await _swap(c,pose)): ok = false
				track.half_width = width
				weather.set_mode(&"clear")
				var sand_pose: Transform3D = track.pose_at(track.length*.5,30.)
				for entry: String in ["power","handbrake"]:
					if not (await _turn_trial(c,sand_pose,80,entry,false)): ok = false
				for up: bool in [false,true]:
					if not (await _air_trim(c,pose,up)): ok = false
				if not (await _banked_drop(c,pose)): ok = false
				if not (await _drop(c,pose)): ok = false
				var road: float = await _top(c,track.pose_at(track.length*.5-900.),false)
				var soft: float = await _top(c,track.pose_at(track.length*.5-900.,30.),true)
				var ratio := soft/maxf(road,1.)
				print(c.id," sand/road ",ratio)
				if ratio<.5 or ratio>.75: ok = false # open ground holds the car back
				for mode in ["clear","rain","snow"]:
					weather.set_mode(mode)
					for dirt: bool in [false,true]:
						var start: Transform3D = track.pose_at(track.length*.5,30. if dirt else 0.)
						for kmh: float in [0.,30.]:
							if not (await _spins(c,start,mode,dirt,kmh)): ok = false
			if not ok: print("handling failed by ",car.id," slope ",slope)
			if not quick and "--handling" not in OS.get_cmdline_user_args():
				if not (await _random_keys(c,pose,slope,weather)): ok = false
			c.free()
			if quick: break
		if quick: break
	world.fine = original
	track.fords = hazards[0]
	track.peat = hazards[1]
	track.corrugations = hazards[2]
	world.surface = surfaces
	track.points = points
	track.sand = sand
	weather.set_mode(&"clear")
	return ok
