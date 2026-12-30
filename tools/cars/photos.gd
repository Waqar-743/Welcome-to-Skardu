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
	if "--driver" in OS.get_cmdline_user_args():
		camera.set_process(false)
		for id in ["jeep","wagon","pickup","compact"]:
			await driver_photos(id, camera, stage)
		camera.target = null
		for i in 12: await process_frame
		quit()
		return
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

## Supplement dress.gd with both steering stops, a cutaway and the bonnet view.
func driver_photos(id, camera, stage):
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(id)
	root.add_child(car)
	car.place(stage)
	camera.target = car
	for i in 20: await process_frame
	car.freeze = true
	car.set_physics_process(false)
	car.set_process(false)
	var model = car.model
	var groups := {}
	for uv in model.interior.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
		if uv.x>1.5: groups[roundi(uv.x)] = true
	for tag in range(2,9):
		assert(groups.has(tag))
	print(id," animation tags ",groups.keys())
	for mesh in [model.driver.mesh, model.interior, model.exterior, model.shell.mesh,
			load("res://vehicles/%s_lod.res" % id)]:
		var triangles := 0
		for s in mesh.get_surface_count():
			triangles += int(mesh.surface_get_array_index_len(s) / 3.)
		print(id," ",mesh.resource_path," surfaces=",mesh.get_surface_count()," triangles=",triangles)
	for shot in ["over","cockpit","bonnet","left","right","profile","profileL","profileR"]:
		camera.mode = 3 if shot=="bonnet" else (2 if shot=="cockpit" else 4)
		camera._process(.05)
		var angle: float = {"left":-.56,"right":.56,"profileL":-.56,"profileR":.56}.get(shot,0.)
		model.animate(angle,0.,car.travel)
		if shot.begins_with("profile"):
			model.shell.hide()
			var t = car.global_transform
			camera.look_at_from_position(t*Vector3(1.66,.82,.09),t*Vector3(.39,.67,.09))
			camera.fov = 46.
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/content/review/%s_clear_%s.jpg" % [id,shot],.95)
	car.free()
