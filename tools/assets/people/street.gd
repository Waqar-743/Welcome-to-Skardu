extends SceneTree
# --fly --quality=2 --time=10 --round=1. Render in the real world and lighting.
var main
var world
var cam
var origin: Vector3
var facing: float
var prefix := "1"
var group: Node3D
func _initialize():
	run.call_deferred()

func place(role, seed, pose, x, z, yaw):
	var v = load("res://props/characters/villager.tscn").instantiate()
	v.setup(seed,role)
	v.play(pose)
	group.add_child(v)
	v.position = Vector3(x,0,z)
	v.rotation.y = yaw
	return v

func shot(id, eye, aim, fov):
	cam.fov = fov
	cam.look_at_from_position(group.to_global(eye),group.to_global(aim))
	cam.reset_physics_interpolation()
	for k in 7:
		await process_frame
	await RenderingServer.frame_post_draw
	var f=ProjectSettings.globalize_path("res://")+"../build/people"+prefix+"_"+id+".jpg"
	root.get_texture().get_image().save_jpg(f,.96)
	print("shot ", id, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--round="):
			prefix = arg.get_slice("=",1)
	main=load("res://main.tscn").instantiate()
	root.add_child(main)
	world=root.get_node("World")
	cam=root.get_camera_3d()
	cam.set_process(false)
	cam.near=.06
	var road=world.nearest_road_point(world.landmark(&"skardu_bazaar").pos)
	var dir=Vector3(road.dir.x,0,road.dir.z).normalized()
	if dir.z<0: dir=-dir
	origin=world.ground(road.pos.x,road.pos.z)+Vector3.UP*.052
	facing=atan2(-dir.x,-dir.z)
	group=Node3D.new()
	main.add_child(group)
	group.position=origin
	group.rotation.y=facing
	cam.position=origin+dir*2+Vector3.UP*1.54
	world.set_focus(cam)
	var actor=load("res://actors/player/player.tscn").instantiate()
	group.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	cam.make_current()
	cam.look_at(origin+Vector3.UP)
	world.set_focus(cam)
	actor.rider.pose(1.,0.,false,false,false)
	for k in 52: await process_frame
	await shot("tailor",Vector3(.98,1.55,-2.97),Vector3(0,.92,0),39)
	await shot("portrait",Vector3(-.52,1.6,-1.39),Vector3(0,1.46,0),28)
	await shot("detail",Vector3(-.22,1.60,-1.49),Vector3(0,1.599,0),15)
	await shot("back",Vector3(-1.,1.54,2.62),Vector3(0,.94,0),42)
	actor.rider.pose(.27,5.5,false,false,false)
	await shot("running",Vector3(-2.58,1.47,-1.78),Vector3(0,.92,0),39)
	await shot("nape",Vector3(.3,1.58,1.48),Vector3(0,1.51,0),19)
	for speed in [1.5,5.5]:
		for k in 8:
			for frame in 5:
				actor.rider.pose(.025 * (1.41 if speed < 2. else 3.69) / speed,speed,false,false,false)
			await shot(("walk" if speed < 2. else "sprint") + str(k),Vector3(2.6,1.51,-1.26),Vector3(0,.90,0),40)
	var bike = load("res://actors/vehicles/motorcycle.tscn").instantiate()
	group.add_child(bike)
	bike.set_physics_process(false)
	bike.model.rest(false)
	actor.position = bike.seat
	actor.rider.pose(.7,0.,false,true,false)
	await shot("riding",Vector3(2.15,1.5,-1.24),Vector3(0,.95,0),39)
	bike.queue_free()
	actor.hide()
	for pair in [[&"elder", 0], [&"auntie", 0], [&"auntie", 1], [&"student", 2], [&"mechanic", 0], [&"farmer", 0], [&"guide", 0], [&"shopkeeper", 1]]:
		var v = place(pair[0], pair[1], &"idle", 0, 0, -.19)
		v.set_process(false)
		v.person.pose(.5, 0., false, false, false)
		var height = 1.6 * v.person.scale.y
		await shot(str(pair[0])+str(pair[1]),Vector3(.14,1.56,-1.49),Vector3(0,height-.075,0),22)
		v.queue_free()
	var bench=load("res://props/street/bench.glb").instantiate()
	group.add_child(bench)
	var left=place(&"elder",0,&"sit",-.39,0,-.14)
	var right=place(&"farmer",2,&"sit",.4,0,.32)
	var listener=place(&"shopkeeper",4,&"stand_shop",1.36,-.35,1.32)
	await shot("bench",Vector3(-.49,1.44,-3.10),Vector3(.29,.81,0),40)
	await shot("side",Vector3(-2.15,1.29,-.54),Vector3(-.39,.71,0),42)
	for v in [left,right,listener,bench]:
		v.queue_free()
	var a=place(&"farmer",0,&"talk",-.65,0,-1.05)
	var b=place(&"guide",2,&"idle",.59,0,1.03)
	var c=place(&"mechanic",4,&"stand_shop",.12,.92,-.23)
	var d=place(&"student",3,&"walk",-1.67,.51,.15)
	var e=place(&"student",2,&"walk",-2.27,.65,.1)
	var h=place(&"shopkeeper",1,&"idle",2.04,1.95,.13)
	for student in [d,e]:
		student.set_process(false)
		student.person.phase=.2 if student==d else .73
		student.person.pose(.1,1.33,false,false,false)
	await shot("street",Vector3(-.26,1.51,-3.55),Vector3(-.21,.91,.15),38)
	await shot("talk",Vector3(.79,1.57,-1.56),Vector3(-.13,1.22,.18),39)
	quit()
