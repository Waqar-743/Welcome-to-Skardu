extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	await process_frame
	if "--wear-check" in OS.get_cmdline_user_args():
		verify_finish()
		quit()
		return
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
	if "--names" in OS.get_cmdline_user_args():
		camera.set_process(false)
		for id in ["jeep","wagon","pickup","compact"]:
			var vehicle = load("res://vehicles/rally_car.tscn").instantiate()
			vehicle.setup(id)
			root.add_child(vehicle)
			vehicle.place(stage)
			camera.target = vehicle
			for i in 8: await process_frame
			vehicle.freeze = true
			var t: Transform3D = vehicle.model.shell.global_transform
			for side in [-1,1,0]:
				if side:
					camera.fov = 38.
					camera.look_at_from_position(t*Vector3(side*5.7,1.25,0),t*Vector3(0,.96,0),t.basis.y)
				else:
					camera.near = .018
					camera.fov = 94.
					camera.look_at_from_position(t*Vector3(.391,1.384,.809),t*Vector3(.391,1.384,.68),t.basis.y)
				for i in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("/content/review/%s_name_%d.jpg"%[id,side],.95)
			vehicle.free()
		camera.target = null
		for i in 6: await process_frame
		quit()
		return
	if "--detail" in OS.get_cmdline_user_args() or "--motion" in OS.get_cmdline_user_args():
		camera.set_process(false)
		if "--motion" in OS.get_cmdline_user_args():
			await road_photos(camera, stage)
		else:
			await detail_photos(camera, stage)
		camera.target = null
		for i in 6: await process_frame
		quit()
		return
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

func detail_photos(camera, stage):
	var weather = root.get_node("Weather")
	for id in ["jeep","wagon","pickup","compact","tyre","driver","cabin","cabin_lod"]:
		for suffix in (["","_lod"] if id not in ["driver","cabin","cabin_lod"] else [""]):
			var mesh = load("res://vehicles/"+id+suffix+".res")
			var triangles := 0
			for s in mesh.get_surface_count():
				triangles += int(mesh.surface_get_array_index_len(s)/3.)
			print(id,suffix," surfaces=",mesh.get_surface_count()," triangles=",triangles)
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	car.place(stage)
	camera.target = car
	for i in 16: await process_frame
	car.freeze = true
	car.set_physics_process(false)
	car.set_process(false)
	var shots := {
		"wheel":[Vector3(.89,.45,-1.18), Vector3(1.,.24,.48)],
		"door":[Vector3(.85,.77,-.22), Vector3(1.,.25,.36)],
		"corner":[Vector3(.45,.89,-1.76), Vector3(.81,.37,-1.)],
		"tailgate":[Vector3(-.04,.91,1.98), Vector3(-.47,.24,1.)],
	}
	var t: Transform3D = car.model.shell.global_transform
	for mode in ["clear","rain","snow","finish"]:
		weather.set_mode(&"clear" if mode=="finish" else StringName(mode))
		if car.model.has_method("set_grime"):
			car.model.set_grime(0. if mode=="clear" else (1. if mode=="finish" else .64))
		elif mode=="finish": continue
		for label in shots:
			var at: Vector3 = t*shots[label][0]
			var offset: Vector3 = t.basis*shots[label][1].normalized()*1.5
			camera.look_at_from_position(at+offset,at,t.basis.y)
			camera.fov = 42.
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/content/review/jeep_%s_%s.jpg"%[mode,label],.97)
	weather.set_mode(&"clear")
	car.free()

func verify_finish() -> void:
	# Exercise wrapped wheel angles, a checkpoint recovery and a restart without
	# depending on rendered colour or a running clock.
	for id in ["jeep","wagon","pickup","compact"]:
		var car = load("res://vehicles/rally_car.tscn").instantiate()
		car.setup(id)
		root.add_child(car)
		car.freeze = true
		car.controls_enabled = true
		var model = car.model
		var tags := {}
		for uv in model.interior.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			if uv.x>1.5: tags[roundi(uv.x)] = true
		for i in range(2,9): assert(tags.has(i))
		var darkest := 1.
		var lightest := 0.
		for c in model.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			darkest = minf(darkest,c.a)
			lightest = maxf(lightest,c.a)
		assert(darkest<.4 and lightest>.95)
		var start := Time.get_ticks_usec()
		for i in range(1,13001):
			model.animate(.1,fmod(-float(i),TAU),car.travel)
			if i==6500: assert(absf(model.grime-.5)<.002)
		var cost := (Time.get_ticks_usec()-start)/13000.
		assert(model.grime==1.)
		car.controls_enabled = false
		car.s = 3600.
		model.animate(0.,0.,car.travel)
		assert(model.grime==1.)
		car.s = 0.
		model.animate(0.,0.,car.travel)
		assert(model.grime==0.)
		print(id," AO=",darkest,"..",lightest," tags=",tags.keys()," finish and restart OK, animate us=",cost)
		car.free()

func road_photos(camera, stage):
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	car.place(stage)
	camera.target = car
	root.get_node("World").set_focus(car)
	for i in 15: await process_frame
	car.controls_enabled = true
	car.autopilot = true
	car.gear = 4
	car.linear_velocity = -car.basis.z*22.
	for label in ["chase","bonnet","trackside","low","side","wheel","rear","drone"]:
		camera.mode = 3 if label=="bonnet" else 0
		var stand: Vector3 = car.global_transform*Vector3(9.,1.1,-10.)
		for i in 10:
			var t: Transform3D = car.get_global_transform_interpolated()
			match label:
				"chase","bonnet": camera._process(1./30.)
				"trackside":
					camera.fov = rad_to_deg(2.*atan(2.9/stand.distance_to(t.origin)))
					camera.look_at_from_position(stand,t*Vector3(0,.15,0))
				"low":
					camera.fov = 40.
					camera.look_at_from_position(t*Vector3(1.1,-.18,-6.3),t*Vector3(0,.12,0))
				"side":
					camera.fov = 44.
					camera.look_at_from_position(t*Vector3(5.6,0.,-.9+i*.01),t*Vector3(0,.08,0))
				"wheel":
					camera.fov = 52.
					camera.look_at_from_position(t*Vector3(1.83,-.22,.32),t*Vector3(.78,-.24,-1.43),t.basis.y)
				"rear":
					camera.fov = 50.
					camera.look_at_from_position(t*Vector3(.7,.08,4.9),t*Vector3(0,.2,-2.))
				"drone":
					camera.fov = 46.
					camera.look_at_from_position(t*Vector3(5.+i*.02,8.4,15.-i*.02),t*Vector3(0,0,-5.))
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("/content/review/%s_%02d.jpg"%[label,i],.91)
		print(label," km/h=",car.speed_kmh()," grime=",car.model.grime)
	root.get_node("World").set_focus(camera)
	car.free()
