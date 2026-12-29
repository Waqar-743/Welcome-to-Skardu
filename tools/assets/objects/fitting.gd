extends SceneTree
## Fixed cameras and poses. Use -- --fly --time=10 --quality=1 --round=N
## --set=town|fleet for the actual starting street and GameSky.
var eye: Camera3D
var label := "0"
var subject := "people"
var street_frame := Transform3D.IDENTITY
const CARS := "res://actors/vehicles/joined/"

func _initialize():
	run.call_deferred()

func shot(id, offset, aim, angle):
	eye.fov = angle
	eye.look_at_from_position(street_frame * offset, street_frame * aim)
	eye.reset_physics_interpolation()
	for _i in 3:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var file: String = "/content/fitting/" + label + "_" + id + ".jpg"
	print("SHOT ", id, " ", img.save_jpg(file,.95), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func show_mesh(id, at, size=1., parent=null):
	var item := MeshInstance3D.new()
	item.mesh = load(CARS+id+".res")
	item.position = at
	item.scale *= size
	(parent if parent else root).add_child(item)
	return item

func measure_lod():
	eye.fov = 62
	for id in ["bike_still","jeep_still","sedan_still","suv_still","van_still","commuter","mountain","sedan","van","suv"]:
		var shell = show_mesh(id,Vector3.ZERO)
		if not id.ends_with("still"):
			for t in [-1,1]:
				if id=="commuter":
					show_mesh("bike_tire",Vector3(0,.32,t*.68),1.,shell)
				else:
					for s in [-1,1]:
						if id=="mountain":
							show_mesh("jeep_tire",Vector3(.814*s,.39,t*1.212),1.,shell)
						else:
							add_wheel(shell,Vector3(s*.732,.31,t*1.23),id=="suv")
		var counts := []
		for dist in [4.,8.,30.,50.]:
			eye.look_at_from_position(Vector3(.6*dist,1.5,.8*dist),Vector3.UP)
			for frame in 3:
				await RenderingServer.frame_post_draw
			counts.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		print("LOD ",id," at 4/8/30/50 m ",counts)
		shell.free()

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--round="): label = arg.get_slice("=",1)
		if arg.begins_with("--set="): subject = arg.get_slice("=",1)
	if subject in ["town","fleet"]:
		await town_people()
		quit()
		return
	eye = Camera3D.new()
	root.add_child(eye)
	eye.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a0b5c9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dde5ee")
	env.ambient_light_energy = .74
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	eye.environment = env
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 15
	sun.light_energy = 1.75
	sun.light_color = Color("fff0db")
	sun.look_at(Vector3(-1,-1.2,.45))
	if subject=="lod":
		sun.shadow_enabled = false
		await measure_lod()
		quit()
		return
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(60,60)
	floor_mesh.material_override = StandardMaterial3D.new()
	floor_mesh.material_override.albedo_color = Color("907f6c")
	root.add_child(floor_mesh)
	if subject in ["people","all"]:
		var rider = load("res://actors/player/rider.gd").new()
		root.add_child(rider)
		rider.pose(.17,0.,false,false,false)
		await shot("back",Vector3(.58,1.54,2.57),Vector3(0,.94,0),42)
		await shot("nape",Vector3(-.38,1.57,1.49),Vector3(0,1.33,0),31)
		await shot("front",Vector3(.89,1.55,-2.8),Vector3(0,.92,0),39)
		await shot("face",Vector3(.34,1.6,-1.46),Vector3(0,1.56,0),16)
		rider.build(1,Color("b5a492"))
		await shot("elder",Vector3(.34,1.6,-1.46),Vector3(0,1.56,0),16)
		rider.free()
	if subject in ["cars","all"]:
		for id in ["sedan","suv","van","jeep_still","bike_still"]:
			var shell = show_mesh(id,Vector3.ZERO)
			var bike = id=="bike_still"
			var suv = id=="suv"
			if not id.ends_with("still"):
				for s in [-1,1]:
					for t in [-1,1]:
						add_wheel(shell,Vector3(s*.732,.31,t*1.23),suv)
			await shot(id,Vector3(2.4,1.46,-1.38) if bike else Vector3(3.4,1.56,-4.53),Vector3(0,.71 if bike else .91,0),36)
			if id == "sedan":
				await shot("rear",Vector3(2.34,1.57,4.8),Vector3(0,.79,0),33)
				await shot("door",Vector3(1.79,1.54,.66),Vector3(.1,.96,-.24),54)
			if not bike:
				var driver = load("res://actors/player/rider.gd").new()
				root.add_child(driver)
				driver.position = {"sedan":Vector3(.36,-.36,.12),"suv":Vector3(.4,-.2,.12),"van":Vector3(.4,-.12,-.55),"jeep_still":Vector3(.4,.105,.18)}[id]
				driver.pose(.7,0.,false,true,true)
				await shot(id+"_seat",Vector3(2.26,1.54,-1.46),driver.position+Vector3.UP*1.35,38)
				driver.free()
			shell.free()
	if subject in ["goods","all"]:
		for item in [["handcart",-1.12,.27],["tea_table",.42,-.09],["crates",1.64,0]]:
			var object = load("res://props/street/"+item[0]+".glb").instantiate()
			root.add_child(object)
			object.position.x = item[1]
			object.rotation.y = item[2]
		await shot("goods",Vector3(.27,1.57,-3.46),Vector3(0,.85,0),40)
	quit()

func add_wheel(shell,at,suv):
	show_mesh("radial",at*Vector3(1.127,1.116,1.133) if suv else at,1.116 if suv else 1.,shell)

func town_people():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var world := root.get_node("World")
	eye = root.get_camera_3d()
	eye.near = .05
	eye.set_process(false)
	var road: Dictionary = world.nearest_road_point(world.ground(-3261,-599))
	var forward: Vector3 = road.dir
	street_frame = Transform3D(Basis.looking_at(forward),road.pos+Vector3.UP*.048)
	eye.position = street_frame * Vector3(0,1.54,2.58)
	world.set_focus(eye)
	var rider = load("res://actors/player/rider.gd").new()
	main.add_child(rider)
	rider.transform = street_frame
	for frame in 18:
		await process_frame
	if subject=="fleet":
		rider.free()
		var group := Node3D.new()
		main.add_child(group)
		group.transform = street_frame
		var car = show_mesh("sedan_still",Vector3.ZERO,1.,group)
		await shot("sedan",Vector3(3.4,1.56,-4.53),Vector3(0,.78,0),36)
		await shot("side",Vector3(5.45,1.,-.87),Vector3(0,.76,0),31)
		await shot("rear",Vector3(2.34,1.57,4.8),Vector3(0,.79,0),33)
		car.free()
		show_mesh("sedan_driven",Vector3.ZERO,1.,group)
		for s in [-1,1]:
			for t in [-1,1]:
				show_mesh("radial_driven",Vector3(s*.732,.31,t*1.23),1.,group)
		await shot("wheel",Vector3(2.1,.83,-2.73),Vector3(.51,.61,-1.11),44)
		await shot("door",Vector3(1.79,1.54,.66),Vector3(.1,.96,-.24),54)
		return
	rider.pose(.25,0.,false,false,false)
	await shot("shoulder",Vector3(.37,1.54,2.58),Vector3(0,1.11,0),43)
	await shot("nape",Vector3(-.44,2.07,1.26),Vector3(0,1.53,0),19)
	await shot("hand",Vector3(-.89,.89,-.5),Vector3(-.28,.73,-.05),25)
	await shot("profile",Vector3(-1.25,1.64,-.82),Vector3(0,1.56,0),17)
	await shot("close",Vector3(-.22,1.61,-1.48),Vector3(0,1.57,0),17)
	rider.build(1,Color("96877b"))
	await shot("elder",Vector3(-.22,1.61,-1.48),Vector3(0,1.57,0),17)
	rider.build(5,Color("b39c8a"))
	await shot("auntie",Vector3(-.22,1.61,-1.48),Vector3(0,1.57,0),17)
