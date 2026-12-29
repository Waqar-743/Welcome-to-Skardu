extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await process_frame
	var world = root.get_node("World")
	var track = root.get_node("Track")
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var camera = load("res://vehicles/car_camera.gd").new()
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	var ghost = load("res://vehicles/ghost_car.tscn").instantiate()
	car.setup(&"jeep")
	ghost.setup(&"wagon")
	root.add_child(car)
	root.add_child(ghost)
	root.add_child(camera)
	camera.target=car
	camera.current=true
	car.place(track.pose_at(1160.))
	world.set_focus(car)
	for i in 16: await process_frame
	car.controls_enabled=true
	car.gear=4
	car.linear_velocity=-car.basis.z*22
	car.autopilot=true
	for i in 22:
		var frame = car.ghost_state()
		var p: Vector3 = car.position-car.basis.x*2.7-car.basis.z*5
		frame[0]=p.x
		frame[1]=world.height_at(p.x,p.z)+.64
		frame[2]=p.z
		ghost.show_state(frame)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/content/action.jpg",.93)
	world.set_focus(camera)
	camera.target = null
	car.free()
	ghost.free()
	for i in 3: await process_frame
	quit()
