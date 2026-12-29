extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var main=load("res://main.tscn").instantiate()
	root.add_child(main)
	var world=root.get_node("World")
	var cam=root.get_camera_3d()
	if not cam:
		cam=Camera3D.new()
		main.add_child(cam)
	var r=world.nearest_road_point(world.landmark(&"skardu_bazaar").pos)
	var dir=Vector3(r.dir.x,0,r.dir.z).normalized()
	var side=dir.cross(Vector3.UP)
	var p=world.ground(r.pos.x,r.pos.z)+Vector3.UP*.06
	var actor=load("res://actors/player/player.tscn").instantiate()
	main.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.teleport(p,atan2(-dir.x,-dir.z))
	cam.make_current()
	cam.set_process(false)
	world.set_focus(cam)
	cam.fov=42
	actor.rider.pose(1.,0.,false,false,false)
	var car
	for id in ["front","side","back","front6","side6","back6","motorcycle","jeep","bazaar"]:
		if car:
			car.queue_free()
			car=null
		if id=="bazaar":
			actor.hide()
			cam.fov=55
			for j in 7:
				var a=load("res://props/characters/villager.tscn").instantiate()
				a.setup([0,1,0,1,0,0,0][j],["elder","guide","mechanic","shopkeeper","student","farmer","guide"][j])
				main.add_child(a)
				var loc=p+side*[-1.5,1.3,-.6,1.95,-2.2,.32,2.8][j]+dir*[1.,2.,1.6,2.5,5.,6.,7.][j]
				a.position=world.ground(loc.x,loc.z)+Vector3.UP*.06
				a.rotation.y=actor.rider.rotation.y+PI+[.6,-.65,-.9,2.9,.2,2.8,.2][j]
			cam.look_at_from_position(p-dir*3+Vector3.UP*1.52,p+dir*6+Vector3.UP*1.38)
		elif id in ["motorcycle","jeep"]:
			car=load("res://actors/vehicles/"+id+".tscn").instantiate()
			main.add_child(car)
			car.freeze=true
			car.position=p
			car.rotation.y=actor.rider.rotation.y
			actor.position=car.model.to_global(car.seat)
			actor.rider.pose(1.,0.,false,true,id=="jeep")
			cam.fov=49
			cam.look_at_from_position(p+side*3.1+dir*1.3+Vector3.UP*1.55,p+Vector3.UP*.98)
		else:
			var axis=side if id.begins_with("side") else (dir if id.begins_with("front") else -dir)
			cam.fov=54
			cam.look_at_from_position(p+axis*(6 if id.ends_with("6") else 2)+Vector3.UP*1.18,p+Vector3.UP*.92)
		for k in 45: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://")+"../build/people_"+id+".png")
		print("shot ",id)
	quit()


