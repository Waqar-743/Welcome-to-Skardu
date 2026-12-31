extends SceneTree
## Xvfb, --fixed-fps 30. Pass -- --quick for head and shoulder fitting.
var camera: Camera3D
var out := "/content/pilot/"
var quick := false

func _initialize() -> void:
	run.call_deferred()

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_jpg(out + label + ".jpg", .96)
	assert(err == OK)

func aim(frame: Transform3D, at: Vector3, direction: Vector3, distance: float, angle: float) -> void:
	camera.fov = angle
	camera.look_at_from_position(frame * (at + direction.normalized() * distance), frame * at)

func portraits(car, prefix: String) -> void:
	car.model.shell.hide()
	car.model.cabin.hide()
	var views := {"side":Vector3.LEFT, "front":Vector3.FORWARD, "quarter":Vector3(-.75, .04, -1),
		"back":Vector3.BACK, "left":Vector3(-.76, .08, 1)}
	for key in views:
		aim(car.model.driver.global_transform, Vector3(.39, 1.585, .25), views[key], .8, 25.)
		await shot(prefix + key)
	for key in ["front", "back"]:
		aim(car.model.driver.global_transform, Vector3(.39, 1.35, .29), views[key], 1.5, 32.)
		await shot(prefix + "suit_" + key)
	if not quick and prefix == "head_":
		car.model.cabin.show()
		car.set_physics_process(false)
		for lock in [-.56, .56]:
			car.model.animate(lock, 0., PackedFloat32Array([0,0,0,0]))
			for frame in 16: await process_frame
			aim(car.model.driver.global_transform, Vector3(.39, 1.23, .15), Vector3.LEFT, 1.5, 43.)
			await shot("steer_left" if lock < 0 else "steer_right")
		car.model.animate(0., 0., PackedFloat32Array([0,0,0,0]))
		car.set_physics_process(true)
	car.model.shell.show()
	car.model.cabin.show()

func exterior(car, prefix: String) -> void:
	car.model.cabin.mesh = car.model.exterior
	for key in ["side", "front", "rear"]:
		var dir: Vector3 = {"side":Vector3.LEFT, "front":Vector3.FORWARD, "rear":Vector3.BACK}[key]
		aim(car.model.driver.global_transform, Vector3(0, .97, 0), dir + Vector3.UP*.18, 4., 38.)
		await shot(prefix + "jeep_" + key)

func onboard(car, pilot, label: String) -> void:
	await process_frame
	camera.mode = 4
	camera._process(.033)
	car.model.driver.visible = not pilot.visible
	await shot(label)

func television(lap, car, pilot) -> void:
	car.hide()
	var tv = load("res://race/broadcast.gd").new()
	root.add_child(tv)
	tv.open(lap, &"jeep")
	tv.set_process(false)
	tv.car.model.driver.material_override = null
	tv.car.model.driver.mesh = pilot.mesh
	tv.eye.current = true
	for index in range(1, 8):
		tv.choice = index
		tv.cut()
		tv._process(1./30.)
		await shot("tv_%d" % index)
	camera.current = true
	tv.free()

## Conservative distance bound. Split broad sloping panels where their
## bounding boxes come close to the head. Refine with individual lock boxes.
func panel_gap(box: AABB, head: Array[AABB], a: Vector3, b: Vector3, c: Vector3) -> float:
	var lo := a.min(b).min(c)
	var hi := a.max(b).max(c)
	var gap := (box.position - hi).max(lo - box.end).max(Vector3.ZERO).length()
	if gap > .035: return gap
	if (hi-lo).length() > .03:
		var ab := (a+b)*.5
		var bc := (b+c)*.5
		var ca := (c+a)*.5
		return minf(minf(panel_gap(box,head,a,ab,ca), panel_gap(box,head,ab,b,bc)),
			minf(panel_gap(box,head,ca,bc,c), panel_gap(box,head,ab,bc,ca)))
	gap = 100.
	for tri in head:
		var d := (tri.position - hi).max(lo - tri.end).max(Vector3.ZERO)
		gap = minf(gap, d.length())
	return gap

func clearance(id: String, car, pilot) -> void:
	var box := AABB(Vector3(.39, 1.60, .25), Vector3.ZERO)
	var head: Array[AABB] = []
	var faces: PackedVector3Array = pilot.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var tri := AABB(faces[i], Vector3.ZERO).expand(faces[i+1]).expand(faces[i+2])
		if tri.position.y >= 1.456:
			box = box.merge(tri)
			head.append(tri)
	var gap := 100.
	for part in [car.model.shell.mesh, car.model.interior, car.model.exterior]:
		var points: PackedVector3Array = part.get_faces()
		for i in range(0, points.size(), 3):
			gap = minf(gap, panel_gap(box, head, points[i], points[i+1], points[i+2]))
	print(id, " head and upper neck triangles ", head.size(), " clearance lower bound mm ", gap * 1000.)

func run() -> void:
	await process_frame
	quick = "--quick" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out)
	var world = root.get_node("World")
	var track = root.get_node("Track")
	var weather = root.get_node("Weather")
	world.apply_quality(1)
	if not quick:
		root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	root.add_child(load("res://world/weather_view.tscn").instantiate())
	# Defer project scripts that depend on autoloads until World is ready.
	camera = load("res://vehicles/car_camera.gd").new()
	root.add_child(camera)
	camera.current = true
	camera.set_process(false)
	var stage: Transform3D = track.pose_at(2060.)
	var focus := Node3D.new()
	root.add_child(focus)
	focus.transform = stage
	world.set_focus(focus)
	for i in (5 if quick else 24): await process_frame
	for id in ["jeep", "wagon", "pickup", "compact"]:
		var car = load("res://vehicles/rally_car.tscn").instantiate()
		car.setup(id)
		root.add_child(car)
		car.place(stage)
		car.freeze = quick
		camera.target = car
		for i in (3 if quick else 12): await process_frame
		car.freeze = true
		var pilot := MeshInstance3D.new()
		pilot.mesh = load("res://vehicles/pilot.res")
		car.model.add_child(pilot)
		pilot.transform = car.model.driver.transform
		pilot.hide()
		print(id, " original driver triangles ", car.model.driver.mesh.get_faces().size()/3,
			" surfaces ", car.model.driver.mesh.get_surface_count())
		clearance(id, car, pilot)
		if not quick:
			pilot.show()
			await onboard(car, pilot, "before_" + id)
			if id == "jeep":
				await portraits(car, "before_")
				await exterior(car, "before_")
		# Use the real MultiMesh so portraits, steering and motion exercise INSTANCE_CUSTOM.
		pilot.hide()
		await onboard(car, pilot, "onboard_" + id)
		if id == "jeep":
			await portraits(car, "head_")
			if not quick: await exterior(car, "after_")
			var stand := MeshInstance3D.new()
			stand.mesh = load("res://vehicles/pilot_stand.res")
			root.add_child(stand)
			car.model.driver.hide()
			stand.transform = stage.translated_local(Vector3(-1.52, 0., -.44))
			stand.position.y = world.height_at(stand.position.x, stand.position.z)
			for key in ["front", "back", "side"]:
				var dir: Vector3 = {"front":Vector3.FORWARD, "side":Vector3.LEFT, "back":Vector3.BACK}[key]
				aim(stand.transform, Vector3.UP*.91, dir, 3.15, 35.)
				await shot("standing_" + key)
			stand.free()
			car.model.driver.show()
			if not quick:
				weather.set_mode(&"rain")
				for i in 12: await process_frame
				await onboard(car, pilot, "rain")
				weather.set_mode(&"clear")
				car.freeze = false
				car.controls_enabled = true
				car.autopilot = true
				car.gear = 4
				car.linear_velocity = -car.basis.z*20.
				var lap = load("res://race/replay.gd").new()
				for i in 30:
					lap.record(i/30., car.s, car.ghost_state())
					await process_frame
				for i in 10:
					await onboard(car, pilot, "driving_%02d" % i)
					print("frame ", i, " speed ", car.speed_kmh())
				for mode in [0, 3]:
					camera.mode = mode
					camera._process(.033)
					await shot("driving_mode_%d" % mode)
				await television(lap, car, pilot)
		camera.target = null
		car.free()
		if quick: break
	world.set_focus(camera)
	for i in 2: await process_frame
	quit()
