extends SceneTree
## Isolated main-pass cost, excluding shadow maps and other vehicles.
func _initialize() -> void:
	run.call_deferred()

func measure(label: String) -> void:
	await RenderingServer.frame_post_draw
	var view := root
	print(label," calls=",view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		" triangles=",view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))

func run() -> void:
	await process_frame
	var track = root.get_node("Track")
	var camera = load("res://vehicles/car_camera.gd").new()
	root.add_child(camera)
	camera.current=true
	await measure("empty")
	var car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	camera.target=car
	car.place(track.pose_at(2060.))
	car.controls_enabled=true
	car.gear=4
	car.linear_velocity=-car.basis.z*23.
	for i in 50: await process_frame
	await measure("chase with live dust and tracks")
	camera.mode=2
	for i in 3: await process_frame
	await measure("cockpit")
	car.free()
	camera.target=null
	for i in 6: await process_frame
	quit()
