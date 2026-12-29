extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	var scene = load("res://vehicles/rally_car.tscn")
	var failed := false
	# Keep 1/60 s integration and batch many ticks per rendered frame.
	Engine.physics_ticks_per_second = 6000
	Engine.max_physics_steps_per_frame = 512
	Engine.time_scale = 100
	Engine.max_fps = 60
	var dry_time := 0.
	var windows := {"clear": Vector2(24,28),"rain": Vector2(29,35),"snow": Vector2(45,58)}
	for mode in windows:
		weather.set_mode(mode)
		for car in load("res://vehicles/rally_car.gd").list():
			var c = scene.instantiate()
			c.setup(car.id)
			root.add_child(c)
			c.place(track.pose_at(612))
			for i in 90: await physics_frame
			var parked: Vector3 = c.position
			for i in 120: await physics_frame
			var drift := parked.distance_to(c.position)
			c.place(track.pose_at(0))
			c.controls_enabled = true
			Input.action_press("accelerate")
			var ticks := 0
			while c.speed_kmh()<60 and ticks<660:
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
			if ticks<300 or ticks>=660 or drift>.005 or c.speed_kmh()>=1 or distance<windows[mode].x or distance>windows[mode].y:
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
	jeep.place(pose)
	jeep.gear = 3
	jeep.linear_velocity = -pose.basis.z*17.
	Input.action_press("steer_right")
	Input.action_press("handbrake")
	var peak_angle := 0.
	var held := 0
	var angle := 0.
	for tick in 180:
		if tick==43:
			Input.action_release("handbrake")
			Input.action_release("steer_right")
			Input.action_press("accelerate")
		if tick==62: Input.action_press("steer_left")
		if tick==83: Input.action_release("steer_left")
		await physics_frame
		var velocity: Vector3 = jeep.basis.transposed()*jeep.linear_velocity
		angle = rad_to_deg(atan2(absf(velocity.x),-velocity.z))
		peak_angle = maxf(peak_angle,angle)
		if angle>=15 and angle<=25 and jeep.throttle>.5: held+=1
	Input.action_release("accelerate")
	print("flick peak ",peak_angle," powered ticks ",held," recovered ",angle)
	if peak_angle>35 or held<10 or angle>4 or absf(jeep.angular_velocity.y)>.2 or jeep.basis.y.y<.85: failed = true
	jeep.free()
	if "--smoke" in OS.get_cmdline_user_args():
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
			var worst := 0.
			var last := 0.
			var ticks := 0
			var start_us := Time.get_ticks_usec()
			while ticks<24000 and dist<5000:
				await physics_frame
				ticks += 1
				var loc: Dictionary = track.locate(c.position,last)
				dist += wrapf(loc.s-last,-2500,2500)
				last = loc.s
				# Log the first powered exit from each of the two tightest corners.
				for apex in [2680,4388]:
					if last>=apex and last<apex+55 and c.throttle>.45 and (exits.is_empty() or exits[-1].x!=apex):
						exits.append(Vector2i(apex,c.gear))
						if c.gear>4 or c.gear<1: failed = true
				peak = maxf(peak,c.speed_kmh())
				worst = maxf(worst,absf(loc.lateral))
				if worst>7 or c.basis.y.y<.4 or (ticks>240 and c.speed_kmh()<1): break
			var crests := []
			for crest in [620,1290,1780,3560,4180]:
				for landing in landings:
					if absf(landing-crest)<20:
						crests.append(crest)
						break
			print(car.id," ",mode," s=",dist," time=",ticks/60.," max=",peak," deviation=",worst," exits ",exits," crests ",crests," us ",(Time.get_ticks_usec()-start_us)/ticks)
			if car.id==&"jeep" and mode=="clear":
				dry_time = ticks/60.
				failed = failed or peak<110 or peak>125 or ticks<13500 or ticks>15600 or crests.size()<2
			if car.id==&"jeep" and mode=="snow" and ticks/60.<dry_time+20: failed = true
			failed = failed or exits.size()!=2 or dist<5000 or ticks>18000 or worst>7 or c.basis.y.y<.4
			c.free()
	quit(int(failed))
