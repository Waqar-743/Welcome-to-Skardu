extends Node3D
## Repeatable in-world captures. Advance the very same physics loop off camera,
## then hold the fleet still for matching exposures in software rendering.
var eye := Camera3D.new()
var sim := Traffic.new()
var cover := GroundCover.new()

func image(label: String, where: Vector3, target: Vector3, fov := 53.) -> void:
	eye.fov = fov
	eye.look_at_from_position(where,target)
	for i in 2: await RenderingServer.frame_post_draw
	print("SHOT ",label," ", get_viewport().get_texture().get_image().save_jpg("/content/review/"+label+".jpg",.96))

func _ready() -> void:
	var country := OS.get_cmdline_user_args().has("--country")
	World.apply_quality(1 if country else 2)
	World.day_length_minutes = 0
	World.time_of_day = 10
	add_child(eye)
	eye.far = 40000
	var view := WorldView.new()
	add_child(view)
	for streamer in view.get_children():
		if streamer is TileStreamer: streamer.budget = 12
	add_child(StreetObjects.new())
	var sky := GameSky.new()
	sky.night_changed.connect(view.set_night)
	add_child(sky)
	add_child(load("res://landmarks/landmarks.gd").new())
	add_child(sim)
	sim.set_physics_process(false)
	add_child(cover)
	var focus := Node3D.new()
	add_child(focus)
	World.set_focus(focus)
	var plaza: Vector3 = World.landmark(&"skardu_bazaar").pos
	if country:
		var east: Vector3 = World.landmark(&"hussainabad").pos+Vector3(1148,0,257)
		plaza = World.nearest_road_point(east).pos
	focus.position = plaza
	eye.position = plaza + Vector3.UP*2
	for i in 540: sim._physics_process(1./60)
	var truck := sim.cars[0]
	for c in sim.cars: print("car ",c.edge," ",c.position," ",c.speed)
	if truck.edge>=0:
		focus.position = truck.position
		eye.position = focus.position + Vector3.UP*3
		for i in 8: await get_tree().process_frame
		var front := truck.heading
		var side := Vector3.UP.cross(front)
		for k in [-1,1]:
			var p: Vector3 = truck.position+front*10+side*(k*5)
			p.y = World.height_at(p.x,p.z)+1.55
			await image("freight"+str(k),p,truck.position+Vector3.UP*1.77,43)
		await image("street",truck.position+front*19-side*1.25+Vector3.UP*3,truck.position+Vector3.UP*1.3,44)
		World.time_of_day = 20.0
		sim._physics_process(1./60)
		await image("evening",truck.position+front*11-side*2+Vector3.UP*1.8,truck.position+Vector3.UP*1.45,45)
	World.time_of_day = 16
	sim._physics_process(1./60)
	for k in [2,1]:
		var c := sim.cars[k]
		if c.edge<0: continue
		focus.position = c.position
		await image("commute"+str(k),c.position+c.heading*6-c.heading.cross(Vector3.UP)*2.6+Vector3.UP*1.64,c.position+Vector3.UP,46)
	sim.hide()
	var best := 0
	var meadow := Vector3.ZERO
	for z in range(-50,51):
		for x in range(-50,51):
			var p := plaza+Vector3(x,0,z)*10
			if not cover._allowed(p.x,p.z): continue
			var score := 0
			for j in range(-2,3):
				for i in range(-2,3):
					if cover._allowed(p.x+i*5,p.z+j*5): score+=1
			if score>best or (score==best and p.distance_to(plaza)<meadow.distance_to(plaza)):
				best = score
				meadow = World.ground(p.x,p.z)
	print("cover location ",meadow," ",best)
	focus.position = meadow
	eye.position = meadow+Vector3.UP
	var times := PackedInt32Array()
	for i in 250:
		var start := Time.get_ticks_usec()
		cover._update(eye.position)
		times.append(Time.get_ticks_usec()-start)
		if cover._index>=121: break
	times.sort()
	print("cover usec frames ",times.size()," max ",times[-1]," median ",times[times.size()/2])
	for i in 8: await get_tree().process_frame
	await image("autumn",meadow+Vector3.UP*1.15,meadow+Vector3(0,.48,-4))
	World.time_of_day = 10
	await image("leaves",meadow+Vector3.UP*.75,meadow+Vector3(.5,.14,-1.8),58)
	get_tree().quit()
