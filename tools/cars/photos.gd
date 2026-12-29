extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	await process_frame
	var world = root.get_node("World")
	var track = root.get_node("Track")
	world.apply_quality(1)
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var camera = load("res://vehicles/car_camera.gd").new()
	root.add_child(camera)
	camera.current=true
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
		camera.set_process(false)
		for angle in ([0,1,2,5,3,4] if id=="jeep" else ([1,2,5,6] if id=="pickup" else [1,2,5])):
			camera.mode=0
			camera.heading=Vector3.ZERO
			if angle==0: camera._process(.05)
			if angle in [1,2,5]:
				var pos: Vector3 = stage*(Vector3(5.,1.22,0) if angle==5 else Vector3(3.29,1.48,-3.766 if angle==1 else 3.766))
				camera.look_at_from_position(pos,stage.origin+Vector3.UP*.95)
				camera.fov=46. if id=="pickup" else 41.
			if angle==6:
				camera.look_at_from_position(stage*Vector3(2.3,3.45,4.3),stage*Vector3(0,1.,1.35))
			if angle==3:
				camera.mode=2
				camera._process(.05)
			if angle==4:
				root.get_node("Weather").set_mode(&"rain")
				camera.mode=2
				camera._process(.05)
				car.rpm=4100
				car.model.animate(.12,0.,car.travel)
				car.set_physics_process(false)
				car.model.paint.set_shader_parameter("sweep",1.05)
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/content/review/"+id+str(angle)+".jpg",.93)
		root.get_node("Weather").set_mode(&"clear")
		car.free()
	camera.target=null
	var ghost=load("res://vehicles/ghost_car.tscn").instantiate()
	ghost.setup(&"jeep")
	root.add_child(ghost)
	ghost.transform=stage.translated(Vector3.UP*.64)
	ghost.model.animate(0.,0.,PackedFloat32Array([0,0,0,0]))
	camera.fov=44.
	for distance in [8,4,2]:
		var at: Vector3=stage.origin+Vector3.UP*.95
		camera.look_at_from_position(at+stage.basis*Vector3(.65,.13,.75)*distance,at)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/content/review/ghost%d.jpg"%distance,.95)
	ghost.free()
	for i in 6: await process_frame
	quit()
