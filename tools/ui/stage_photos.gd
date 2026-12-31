extends SceneTree
## godot --path game --resolution 1600x900 -s /content/p/tools/ui/stage_photos.gd
## Eye station, lateral offset, height, target station, depression and vertical FOV.
const VIEWS=[
	[2110.,-46.,38.,2296.,10.,48.],
	[3070.,-62.,49.,3230.,12.,46.],
	[3420.,-37.,32.,3560.,9.,43.],
	[2460.,48.,52.,2250.,11.,50.]]
const OUT="/content/stage"

func _initialize():
	run.call_deferred()

func run():
	await process_frame
	var world=root.get_node("World")
	var weather=root.get_node("Weather")
	var track=root.get_node("Track")
	root.size=Vector2i(1600,900)
	root.scaling_3d_scale=1.
	root.msaa_3d=Viewport.MSAA_4X
	world.quality=2
	world.time_of_day=Settings.DAY
	world.day_length_minutes=0.
	# Use the game's ground, lighting and weather. Event also builds parked cars.
	var scene=Node3D.new()
	root.add_child(scene)
	scene.add_child(load("res://world/world_view.gd").new())
	scene.add_child(load("res://world/sky.gd").new())
	scene.add_child(load("res://world/weather_view.tscn").instantiate())
	var eye=Camera3D.new()
	eye.far=40000.
	eye.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	scene.add_child(eye)
	eye.current=true
	DirAccess.make_dir_recursive_absolute(OUT)
	var failed=false
	for i in VIEWS.size():
		var view=VIEWS[i]
		var p: Vector3=track.pose_at(view[0],view[1]).origin
		p.y=maxf(p.y,track.pos_at(view[0]).y)+view[2]
		var target: Vector3=track.pos_at(view[3])
		target.y=p.y
		eye.look_at_from_position(p,target)
		eye.rotate_object_local(Vector3.RIGHT,-deg_to_rad(view[4]))
		eye.fov=view[5]
		weather.set_mode(&"clear")
		world.set_focus(eye)
		for j in 160: await process_frame
		for mode in weather.MODES:
			weather.set_mode(mode)
			for j in 12: await process_frame
			await RenderingServer.frame_post_draw
			var image=root.get_texture().get_image()
			var path=OUT.path_join("stage_%s_%d.webp"%[mode,i+1])
			if image.get_size()!=Vector2i(1600,900) or image.save_webp(path,true,.94)!=OK:
				push_error("Could not capture "+path)
				failed=true
			else: print("SHOT ",path)
	quit(int(failed))
