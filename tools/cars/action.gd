extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func snap(label: String,car) -> void:
	await RenderingServer.frame_post_draw
	var relative: Vector3 = car.get_global_transform_interpolated().affine_inverse()*root.get_camera_3d().position
	print(label," km/h ",car.speed_kmh()," relative ",relative)
	if label.begins_with("eye") or label.begins_with("bonnet"):
		var expected := Vector3(.39,.844,.355) if label.begins_with("eye") else Vector3(0,.799,-.933)
		if relative.distance_to(expected)>.01 or absf(car.speed_kmh()-100.)>2.:
			push_error("Moving camera outside tolerance")
			failed=true
	root.get_texture().get_image().save_jpg("/content/review/"+label+".jpg",.95)

func run() -> void:
	await process_frame
	var world = root.get_node("World")
	var track = root.get_node("Track")
	var weather = root.get_node("Weather")
	world.apply_quality(1)
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var camera = load("res://vehicles/car_camera.gd").new()
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	root.add_child(camera)
	camera.target=car
	camera.current=true
	car.place(track.pose_at(2060.))
	world.set_focus(car)
	for i in 22: await process_frame
	car.controls_enabled=true
	var fps := "30" if "--30" in OS.get_cmdline_user_args() else "60"
	for mode in [2,3]:
		car.place(track.pose_at(2060.))
		car.gear=5
		car.linear_velocity=-car.basis.z*27.9
		camera.mode=mode
		for i in int(fps):
			if car.speed_kmh()<100.: Input.action_press("accelerate")
			else: Input.action_release("accelerate")
			await process_frame
		await snap(("eye" if mode==2 else "bonnet")+fps,car)
	Input.action_release("accelerate")
	if fps=="60":
		world.set_focus(camera)
		camera.target=null
		car.free()
		for i in 6: await process_frame
		quit(int(failed))
		return
	camera.mode=0
	for name in ["dust","slide","rain","snow","chase","ghost"]:
		weather.set_mode(name if name in ["rain","snow"] else "clear")
		car.place(track.pose_at(2060.))
		car.gear=4
		car.linear_velocity=-car.basis.z*22.45
		var ghost
		var road: Basis = car.basis
		if name=="ghost":
			ghost=load("res://vehicles/ghost_car.tscn").instantiate()
			ghost.setup(&"jeep")
			root.add_child(ghost)
		camera.set_process(name in ["chase","ghost","rain","snow"])
		for i in 54:
			if car.speed_kmh()<80.: Input.action_press("accelerate")
			else: Input.action_release("accelerate")
			if name=="slide":
				if i==24:
					Input.action_press("steer_right")
					Input.action_press("handbrake")
				if i==45:
					Input.action_release("steer_right")
					Input.action_release("handbrake")
					Input.action_press("steer_left")
			if ghost:
				var frame = car.ghost_state()
				var p: Vector3 = car.position-car.basis.x*3.-car.basis.z*7.
				frame[0]=p.x
				frame[1]=world.height_at(p.x,p.z)+.64
				frame[2]=p.z
				ghost.show_state(frame)
			if not camera.is_processing():
				var t: Transform3D=car.get_global_transform_interpolated()
				if name=="slide":
					t.basis=road
					if i==53: print("slide deg ",rad_to_deg(asin(car.linear_velocity.normalized().dot(car.basis.x))))
				camera.fov=39.
				if name=="slide":
					camera.look_at_from_position(t*Vector3(-6.6,1.2,6.4),t*Vector3(0,.55,1.85))
				else:
					camera.look_at_from_position(t*Vector3(11.87,1.13,-7.4),t*Vector3(0,.79,6.))
			await process_frame
		await snap(name,car)
		Input.action_release("steer_left")
		Input.action_release("accelerate")
		if ghost: ghost.free()
	world.set_focus(camera)
	camera.target = null
	car.free()
	for i in 6: await process_frame
	quit(int(failed))
