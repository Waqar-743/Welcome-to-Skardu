extends SceneTree
## Medium, 1600x900. Run with -s ../tools/track/shore.gd -- /content/before
var camera := Camera3D.new()
var focus := Node3D.new()
var output := "/content/review"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await process_frame
	if OS.get_cmdline_user_args().size():
		output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	var world = root.get_node("World")
	var track = root.get_node("Track")
	world.apply_quality(1)
	root.add_child(load("res://world/world_view.gd").new())
	var sky = load("res://world/sky.gd").new()
	root.add_child(sky)
	root.add_child(load("res://world/weather_view.tscn").instantiate())
	var event = load("res://event/event.tscn").instantiate()
	root.add_child(event)
	root.add_child(camera)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = .035
	camera.far = 40000.
	camera.current = true
	root.add_child(focus)
	world.set_focus(focus)
	# The official in the first group holds the flag just past s 10.
	var official: Transform3D = event.officials[0]
	var foot: Vector3 = official.origin + official.basis.x * .36
	await shot("flag10", &"clear", foot + Vector3(-3.2,1.2,-2.4), foot + Vector3.UP*.98, 43.)
	# Reproduce the browser's Medium shadow resolution in this native test.
	sky.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sky.sun.directional_shadow_max_distance = 70.
	await shot("flag10_web", &"clear", foot + Vector3(-3.2,1.2,-2.4), foot + Vector3.UP*.98, 43.)
	await shot("flag500_web", &"clear", track.pos_at(480)+Vector3.UP*1.65, track.pos_at(500), 46.)
	var right: Vector3 = track.pose_at(500,7.).origin
	await shot("right500_web", &"clear", right+Vector3(-2,1.6,-3.46), right+Vector3.UP*.42, 42.)
	sky._quality(1)
	for s in [430,520,640]:
		var p: Vector3 = track.pose_at(s,-7.5 if s == 640 else -5.).origin
		var bank: Vector3 = {430:Vector3(3680,15,-2390),520:Vector3(3590,14,-2470),640:Vector3(3490,13,-2550)}[s]
		for eye in [1.4,3.8]:
			await shot("river%d_%.1f" % [s,eye], &"clear", p + Vector3.UP*eye, bank, 37.)
		if s == 520:
			for mode in [&"rain",&"snow"]:
				await shot("river520_" + mode, mode, p + Vector3.UP*3.8, bank, 37.)
	var road: Vector3 = track.pos_at(480)
	for dir in [-1,1]:
		await shot("snow480_%d" % dir, &"snow", road + Vector3.UP*1.65,
			track.pose_at(480 + dir*17,-5.).origin, 59.)
	for offset in [0.,.12,.24]:
		await shot("far_%.2f" % offset, &"clear", Vector3(3691.+offset,63,-2552), Vector3(3460,14,-2280), 9.)
	await shot("bank", &"clear", Vector3(3453,18,-2285), Vector3(3460,13.8,-2272), 34.)
	quit()

func shot(label: String, mode: StringName, eye: Vector3, aim: Vector3, fov: float) -> void:
	if OS.get_cmdline_user_args().size()>1 and not label in OS.get_cmdline_user_args(): return
	root.get_node("Weather").set_mode(mode)
	focus.position = eye
	camera.look_at_from_position(eye, aim)
	camera.fov = fov
	# Stream the terrain tiles even on slow rigs without drawing the warm-up frames.
	RenderingServer.render_loop_enabled = false
	for i in 30:
		OS.delay_msec(5)
		await process_frame
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var result := picture.save_jpg(output.path_join(label + ".jpg"), .97)
	print(label," ",picture.get_size()," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," save=",result)
