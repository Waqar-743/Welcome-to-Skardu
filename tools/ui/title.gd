extends SceneTree
## Takes the cover picture, game/web/loading.jpg, from the running game. godot --path game --fixed-fps 30 --resolution 2520x1080 -s ../tools/ui/title.gd
func _initialize():
	run.call_deferred()

func run():
	await process_frame
	root.size=Vector2i(2520,1080)
	var main=load("res://main.tscn").instantiate()
	root.add_child(main)
	var world=root.get_node("World")
	var track=root.get_node("Track")
	var race=get_first_node_in_group("rally_control")
	race.hud.hide()
	while race.opening: await process_frame
	race.set_process(false)
	race.set_physics_process(false)
	race.preview.hide()
	race.preview.remove_from_group("vehicle")
	world.apply_quality(2)
	root.msaa_3d=Viewport.MSAA_4X
	root.scaling_3d_scale=1.
	root.get_node("Weather").set_mode(&"clear")
	var car=load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	car.freeze=true
	main.add_child(car)
	car.model.driver.hide()
	# Right tyres on the sand. Run the suspension and dust for a second.
	var s=3690.
	car.place(track.pose_at(s,4.6),s)
	var eye=Camera3D.new()
	eye.far=40000
	eye.fov=17.
	main.add_child(eye)
	eye.current=true
	world.set_focus(car)
	for i in 200:
		frame_car(car,eye,world)
		await process_frame
	car.freeze=false
	car.controls_enabled=true
	car.gear=4
	car.linear_velocity=-car.basis.z*24.
	Input.action_press("accelerate")
	for i in 30:
		await process_frame
		frame_car(car,eye,world)
	Input.action_release("accelerate")
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	print("TITLE ", image.get_size())
	var saved = image.save_jpg("/content/title.jpg",.93)
	# Print the matching inline preview for the next shell refresh.
	image.resize(56,24,Image.INTERPOLATE_LANCZOS)
	var uri = "data:image/webp;base64,"+Marshalls.raw_to_base64(image.save_webp_to_buffer(true,.48))
	if uri.length()<2048: print("PREVIEW ",uri)
	quit(int(saved!=OK))

func frame_car(car,eye,world):
	var t: Transform3D=car.get_global_transform_interpolated()
	var at=t*Vector3(12.,0.,24.)
	at.y=world.height_at(at.x,at.z)+1.15
	eye.look_at_from_position(at,t.origin+Vector3.UP*1.05)
	eye.rotate_object_local(Vector3.UP,.137)
