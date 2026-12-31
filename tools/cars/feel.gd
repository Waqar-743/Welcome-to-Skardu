extends SceneTree
# Films a corner, a drift, a jump and the cockpit with the player's own keys.
# Usage on the workstation: godot --path game --fixed-fps 30 -s ../tools/cars/feel.gd

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	await process_frame
	var world = root.get_node("World")
	var track = root.get_node("Track")
	world.apply_quality(2)
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var camera = load("res://vehicles/car_camera.gd").new()
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	root.add_child(camera)
	camera.target=car
	camera.current=true
	DirAccess.make_dir_recursive_absolute("/content/feel")
	# name, start, speed, camera, frames, {frame: [press, release]}
	var takes := [
		["turn",2060.,16.,0,90,{15:[["steer_left"],[]],45:[["steer_right"],["steer_left"]],75:[[],["steer_right"]]}],
		["drift",2060.,19.,0,150,{15:[["steer_left","handbrake"],[]],27:[[],["handbrake"]],80:[["steer_right"],["steer_left"]],105:[[],["steer_right"]]}],
		["sand",2130.,17.,0,120,{12:[["steer_right","handbrake"],[]],24:[[],["handbrake"]],80:[[],["steer_right"]]}],
		["jump604",565.,25.,0,100,{}],
		["jump1266",1225.,27.,0,100,{}],
		["jump3550",3508.,27.,0,100,{}],
		["cockpit",2060.,18.,2,60,{20:[["steer_left"],[]],45:[[],["steer_left"]]}],
	]
	for t in takes:
		var pose: Transform3D=track.pose_at(t[1])
		if t[0]=="sand":
			pose.origin+=pose.basis.x*13.
			pose.origin.y=world.height_at(pose.origin.x,pose.origin.z)+.7
		car.place(pose)
		world.set_focus(car)
		camera.mode=t[3]
		camera.heading=Vector3.ZERO
		for i in 25: await process_frame
		car.controls_enabled=true
		car.gear=3 if t[2]<20. else 4
		car.linear_velocity=-car.basis.z*t[2]
		Input.action_press("accelerate")
		var top := 0.
		var air := 0
		var longest := 0
		for i in t[4]:
			if t[5].has(i):
				for k in t[5][i][0]: Input.action_press(k)
				for k in t[5][i][1]: Input.action_release(k)
			await process_frame
			var v: Vector3=car.linear_velocity
			var slip := rad_to_deg(atan2(v.dot(car.basis.x),-v.dot(car.basis.z)))
			top=maxf(top,absf(slip))
			air=air+1 if car.position.y-world.height_at(car.position.x,car.position.z)>.85 else 0
			longest=maxi(longest,air)
			if i%10==9:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("/content/feel/%s_%03d.jpg"%[t[0],i+1],.9)
				print(t[0]," ",i+1," km/h ",snappedf(car.speed_kmh(),.1)," slip ",snappedf(slip,.1)," yaw ",snappedf(rad_to_deg(car.angular_velocity.y),.1)," high ",snappedf(car.position.y-world.height_at(car.position.x,car.position.z),.01))
		print(t[0]," largest slip ",snappedf(top,.1)," longest air s ",longest/30.)
		for k in ["accelerate","steer_left","steer_right","handbrake"]: Input.action_release(k)
	world.set_focus(camera)
	camera.target=null
	car.free()
	for i in 6: await process_frame
	quit()
