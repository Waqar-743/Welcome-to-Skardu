extends SceneTree
## GPU milliseconds per frame at stations around the lap, with the road camera. Run like survey.gd:
## vglrun -d egl0 godot --path game -s tools/look/cost.gd -- --map=deosai
func _initialize() -> void: run.call_deferred()


func run() -> void:
	await process_frame
	var world := root.get_node("World")
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var scene := Node3D.new()
	root.add_child(scene)
	world.quality = 1
	root.scaling_3d_scale = 1.
	for path: String in ["res://world/world_view.gd","res://world/sky.gd"]: scene.add_child(load(path).new())
	scene.add_child(load("res://event/event.tscn").instantiate())
	scene.add_child(load("res://world/weather_view.tscn").instantiate())
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	car.freeze = true
	scene.add_child(car)
	var cam = load("res://vehicles/car_camera.gd").new()
	scene.add_child(cam)
	cam.target = car
	cam.current = true
	world.set_focus(car)
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	for mode: StringName in [&"clear",&"rain",&"snow"]:
		weather.set_mode(mode)
		var all := PackedFloat32Array()
		var worst := [0.,0.]
		for k in 24:
			var s: float = track.length*k/24.
			car.place(track.pose_at(s))
			car.reset_physics_interpolation()
			cam._process(0.)
			for i in 25: await RenderingServer.frame_post_draw
			var t := PackedFloat32Array()
			for i in 25:
				await RenderingServer.frame_post_draw
				t.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			t.sort()
			all.append(t[12])
			if t[12]>worst[0]: worst = [t[12],s]
		all.sort()
		print("COST ",world.map_id," ",mode," median %.2f ms, worst %.2f ms at %d m"%[all[12],worst[0],worst[1]])
	quit()
