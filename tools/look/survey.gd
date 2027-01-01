extends SceneTree
## Run on sar-look with survey.sh. A frame is a real draw, including GPU readback
## only for the last frame at each station, after frame measurements.
var out := "/content/look-shots"
var high := false
var passes := 2
var view
var cam
var car
var track
var weather
var world
var scene
var index := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	world = root.get_node("World")
	track = root.get_node("Track")
	weather = root.get_node("Weather")
	var frames := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): out = "/content/"+arg.trim_prefix("--folder=")
		if arg.begins_with("--photos="): frames = arg.trim_prefix("--photos=")
		if arg.begins_with("--passes="): passes = int(arg.trim_prefix("--passes="))
		if arg=="--high": high = true
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	scene = Node3D.new()
	root.add_child(scene)
	world.quality = 2 if high else 1
	root.scaling_3d_scale = 1.
	root.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED
	view = load("res://world/world_view.gd").new()
	scene.add_child(view)
	scene.add_child(load("res://world/sky.gd").new())
	scene.add_child(load("res://event/event.tscn").instantiate())
	scene.add_child(load("res://world/weather_view.tscn").instantiate())
	car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	car.freeze = true
	scene.add_child(car)
	cam = load("res://vehicles/car_camera.gd").new()
	scene.add_child(cam)
	cam.target = car
	cam.current = true
	world.set_focus(car)
	for item in frames.split(",",false):
		var parts := item.split(":")
		var s := float(parts[0])
		var kind := parts[1] if parts.size()>1 else "chase"
		var mode := parts[2] if parts.size()>2 else "clear"
		weather.set_mode(StringName(mode))
		car.visible = kind not in ["air","stage","plain","bear","home","post","tent","vista"]
		var pose: Transform3D = track.pose_at(s)
		car.place(pose)
		car.reset_physics_interpolation()
		cam.target = car
		cam.mode = 2 if kind=="cockpit" else 0
		cam._process(0.)
		if kind not in ["cockpit","chase"]:
			cam.target = null
			cam.fov = 48.
			var eye: Vector3 = track.pose_at(s+7.,-6.4).origin+Vector3.UP*1.55
			var aim: Vector3 = car.global_position+Vector3.UP*.53
			if kind=="plain":
				eye = pose.origin+Vector3.UP*1.66
				aim = eye-pose.basis.z*30.-Vector3.UP*2.5
			if kind=="air" or kind=="stage":
				eye = track.pose_at(s,-44.).origin+Vector3.UP*(82. if kind=="air" else 35.)
				aim = track.pos_at(s+103.)
				cam.fov = 51.
			if kind=="card":
				eye = track.pose_at(s-11.,-5.).origin+Vector3.UP*3.
				aim = track.pos_at(s+6.)+Vector3.UP*1.34
				cam.fov = 41.
			if kind=="angle" or kind=="vista":
				eye = pose.origin+Vector3(float(parts[3]),float(parts[4]),float(parts[5]))
				eye.y = max(eye.y,world.height_at(eye.x,eye.z)+1.)
				aim = pose.origin+Vector3(float(parts[6]),float(parts[7]),float(parts[8]))
				cam.fov = float(parts[9])
			if kind=="tent" or kind=="post":
				var side := -1 if kind=="tent" else 1
				eye = track.pose_at(s-6.,side*14.).origin+Vector3.UP*1.64
				aim = track.pose_at(s,side*25.).origin+Vector3.UP*1.63
			if kind=="bear" or kind=="home":
				for child in view.get_children():
					if "_bear" in child:
						aim = child._bear if kind=="bear" else child._homes[0]
						print("CHECK ",kind," ",aim," ",track.locate(aim))
						aim.y += .215 if kind=="home" else .72
						eye = aim+Vector3(1.,.21,1.)*(2. if kind=="home" else 6.)
			cam.look_at_from_position(eye,aim)
		for i in ((6 if high else 15) if index==0 else (2 if high else 3)):
			await RenderingServer.frame_post_draw
		if kind=="home":
			for i in 10:
				await RenderingServer.frame_post_draw
		var durations := []
		var start := Time.get_ticks_usec()
		for frame in passes:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			durations.append((now-start)*.001)
			start = now
		durations.sort()
		var id := "%02d_%s_%s_%04d_%s"%[index,world.map_id,mode,int(s),kind]
		var image := root.get_texture().get_image()
		if high:
			image.save_webp(out.path_join(id+".webp"),true,.95)
		else:
			image.save_jpg(out.path_join(id+".jpg"),.96)
		print("SHOT ",id," ",image.get_size()," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" tris ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," ms ",durations[passes/2])
		index += 1
	quit()
