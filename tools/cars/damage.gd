extends SceneTree
## Pictures of damaged cars on the plain: --path game -s ../tools/cars/damage.gd -- FOLDER
func _initialize(): run.call_deferred()
func run():
	await process_frame
	var out=OS.get_cmdline_user_args()[0]
	var track=root.get_node("Track")
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var eye=Camera3D.new()
	root.add_child(eye)
	eye.fov=38
	eye.far=40000
	eye.current=true
	for id in [&"jeep",&"wagon",&"pickup",&"compact"]:
		var car=load("res://vehicles/rally_car.tscn").instantiate()
		car.setup(id)
		root.add_child(car)
		root.get_node("World").set_focus(car)
		car.place(track.pose_at(60))
		for j in 2:
			if j==1:
				for hit in [[Vector3(.6,.3,-2),Vector3(-.2,0,1)],[Vector3(-.5,.3,-2),Vector3(.1,0,1)],[Vector3(-1,.5,-.9),Vector3(1,0,0)],[Vector3(-1,.5,1.),Vector3(1,0,0)]]:
					car.damage.multiplier=.5
					car.damage.cooldown=0.
					car.damage.strike(52.,hit[0],hit[1].normalized())
			for i in 45: await physics_frame
			var p=car.global_position
			eye.global_position=p+track.pose_at(60).basis*Vector3(-3.4,1.2,-5.2)
			eye.look_at(p+Vector3.UP*.15)
			for i in 8: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s%d.jpg"%[out,id,j],.9)
			print("SHOT ",id,j)
		car.free()
	quit()
