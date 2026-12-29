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
	var brakes := []
	for weather_id in ["clear","rain","snow"]:
		weather.set_mode(weather_id)
		var vehicle = scene.instantiate()
		vehicle.setup(&"jeep")
		root.add_child(vehicle)
		vehicle.place(track.pose_at(612))
		for i in 90: await physics_frame
		var parked: Vector3 = vehicle.position
		for i in 120: await physics_frame
		var drift := parked.distance_to(vehicle.position)
		vehicle.place(track.pose_at(0))
		vehicle.controls_enabled = true
		vehicle.manual = false
		Input.action_press("accelerate")
		var ticks := 0
		while vehicle.speed_kmh()<60 and ticks<600:
			ticks+=1
			await physics_frame
		Input.action_release("accelerate")
		vehicle.manual = true
		Input.action_press("brake")
		var p: Vector3 = vehicle.position
		for i in 420:
			await physics_frame
			if vehicle.speed_kmh()<1: break
		Input.action_release("brake")
		var distance := p.distance_to(vehicle.position)
		print(weather_id," drift=",drift," acceleration=",ticks/60.," braking=",distance)
		failed = failed or ticks>=600 or drift>.005 or vehicle.speed_kmh()>=1 or distance<8 or distance>55
		brakes.append(distance)
		vehicle.free()
	failed = failed or not (brakes[0]<brakes[1] and brakes[1]<brakes[2])
	for car in load("res://vehicles/rally_car.gd").list():
		for mode in ["clear","rain","snow"]:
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
				peak = maxf(peak,c.speed_kmh())
				worst = maxf(worst,absf(loc.lateral))
				if worst>11 or c.basis.y.y<.4 or (ticks>240 and c.speed_kmh()<1): break
				if ticks==180 and "--smoke" in OS.get_cmdline_user_args():
					print("SMOKE ",dist," ",peak)
					quit(int(dist<5))
					return
			print(car.id," ",mode," s=",dist," time=",ticks/60.," max=",peak," deviation=",worst," us ",(Time.get_ticks_usec()-start_us)/ticks)
			if car.id==&"jeep" and mode=="clear":
				failed = failed or peak<115 or peak>125 or ticks<13200 or ticks>15600
			failed = failed or dist<5000 or ticks>18000 or worst>11 or c.basis.y.y<.4
			c.free()
	quit(int(failed))


