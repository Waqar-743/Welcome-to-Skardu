extends SceneTree
## Headless check that a rolled car stays on top of the ground: run with -s tools/cars/roll.gd
func _initialize(): run.call_deferred()
func run():
	await process_frame
	var W=root.get_node("World")
	var T=root.get_node("Track")
	root.add_child(load("res://world/world_view.gd").new())
	var bad=0
	for id in [&"jeep",&"wagon",&"pickup",&"compact"]:
		for s in [450,500,560,2900]:
			for flip in [0.0,PI*.5,PI]:
				var c=load("res://vehicles/rally_car.tscn").instantiate()
				c.setup(id)
				root.add_child(c)
				c.place(T.pose_at(s,-16).rotated_local(Vector3.UP,PI*.5))
				W.set_focus(c)
				c.rotate_object_local(Vector3.BACK,flip)
				c.position.y+=1.2
				c.linear_velocity=-c.basis.z*17
				c.controls_enabled=true
				var low=9.0
				var top=0.0
				for i in 900:
					await physics_frame
					if i>30 and not c.wading: low=minf(low,c.position.y-W.height_at(c.position.x,c.position.z))
					top=maxf(top,c.position.y-W.height_at(c.position.x,c.position.z))
				if low<.25 or not is_finite(c.position.x): bad+=1
				print(id," s ",s," flip ",snappedf(flip,.1)," lowest ",snappedf(low,.01)," highest ",snappedf(top,.1)," up ",snappedf(c.basis.y.y,.01)," v ",snappedf(c.speed_kmh(),.1)," river ",c.wading)
				c.free()
	print("bad ",bad)
	quit()
