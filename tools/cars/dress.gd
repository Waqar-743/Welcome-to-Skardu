extends SceneTree
## Pictures of the liveries, lamps, windscreen beads and the over-shoulder view. Writes /content/review.
func _initialize():
	run.call_deferred()

func run():
	await process_frame
	var world = root.get_node("World")
	var track = root.get_node("Track")
	var weather = root.get_node("Weather")
	world.apply_quality(1)
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	root.add_child(load("res://world/weather_view.tscn").instantiate())
	var camera = load("res://vehicles/car_camera.gd").new()
	root.add_child(camera)
	camera.current=true
	camera.set_process(false)
	var stage = track.pose_at(2100.)
	var focus = Node3D.new()
	root.add_child(focus)
	focus.transform = stage
	world.set_focus(focus)
	for i in 26: await process_frame
	for id in ["jeep","wagon","pickup","compact"]:
		var car=load("res://vehicles/rally_car.tscn").instantiate()
		car.setup(id)
		root.add_child(car)
		car.place(stage)
		camera.target=car
		for shot in ["clear_front","clear_side","clear_rear","clear_over","rain_front","rain_low","rain_cockpit","rain_over","snow_low"]:
			var part=shot.split("_")
			weather.set_mode(StringName(part[0]))
			camera.heading=Vector3.ZERO
			camera.mode={"cockpit":2,"over":4}.get(part[1],0)
			camera._process(.05)
			if part[1] in ["front","side","rear","low"]:
				var pos: Vector3 = stage*{"side":Vector3(5.,1.22,0),"front":Vector3(3.29,1.48,-3.766),"rear":Vector3(3.29,1.48,3.766),"low":Vector3(-.9,.75,-6.6)}[part[1]]
				camera.look_at_from_position(pos,stage.origin+Vector3.UP*.95)
				camera.fov=46.
			for i in 14: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/content/review/"+id+"_"+shot+".jpg",.93)
		car.free()
	quit()
