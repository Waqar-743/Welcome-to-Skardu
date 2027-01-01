extends SceneTree
## Stand at eye height on the racing line. Use the real terrain, weather and event.
## In cube mode capture the six 90-degree faces without nearby props in reflection.
const STATIONS := [0,270,590,905,986,1130,1360,1615,1848,2010,2220,2480,2820,3000,3068,3230,3460,3830,4150,4235,4380,4670,4940,5110,5500,5880,6190]

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	await process_frame
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	var world := root.get_node("World")
	if not world.deosai:
		push_error("Need --map=deosai")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var cube := "--cube" in args
	var stations := STATIONS.duplicate()
	for arg in args:
		if arg.begins_with("--at="):
			stations.clear()
			for at in arg.trim_prefix("--at=").split(","):
				stations.append(int(at))
	var camera := Camera3D.new()
	camera.fov = 90 if cube else 65
	camera.near = .18
	camera.far = 40000
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(camera)
	camera.position = track.pos_at(2220) + Vector3.UP * 4
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	if not cube:
		root.add_child(load("res://world/weather_view.tscn").instantiate())
		root.add_child(load("res://event/event.tscn").instantiate())
	var modes := ["clear","rain","snow"]
	if "--quick" in args:
		modes = ["clear"]
	for mode in modes:
		weather.set_mode(mode)
		for i in (6 if cube else stations.size()):
			if cube:
				var d: Vector3 = [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.DOWN][i]
				camera.look_at(camera.position+d,Vector3.BACK if i>=4 else Vector3.UP)
			else:
				var station := float(stations[i])
				var eye: Vector3 = track.pose_at(station,.32).origin+Vector3.UP*1.50
				camera.look_at_from_position(eye,track.pos_at(station+14)+Vector3.UP*.82)
			for frame in (9 if i==0 else (2 if cube else 4)):
				await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var result: int
			if cube:
				result = img.save_png("/content/%s%d.png" % [mode,i])
			else:
				result = img.save_jpg("/content/eyes/%s-%04d.jpg" % [mode,stations[i]],.91)
			if result != OK:
				quit(1)
				return
			print("SHOT ",mode," ",i," ",img.get_size()," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	quit()
