extends SceneTree

var fails=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		fails+=1
		push_error(what)

func shade(c,track):
	# Midway through the long shadow before the 1772 m jump.
	var model=c.model
	var w=root.get_node("World")
	var shadow=w.map_data.get("shadow_test",0.)
	var original=w._sun_map
	if w.deosai:
		# Open plateau. Exercise the same car response with controlled lighting.
		w._sun_map=original.duplicate()
		w._sun_map.fill(0)
	c.place(track.pose_at(shadow))
	model._process(Settings.CAR_SUN_TIME)
	check(model.sun_target<.25 and model.sun_level>model.sun_target and model.sun_level<1.,"enter dune shade gradually")
	for mat in [model.paint,model.glass,model.tyre_finish]:
		check(mat.get_shader_parameter("sun_visibility")==model.sun_level,"shared sun visibility")
	var dark=model.sun_level
	if w.deosai: w._sun_map.fill(255)
	c.place(track.pose_at(0.))
	model._process(Settings.CAR_SUN_TIME+1./Settings.CAR_SUN_RATE)
	check(model.sun_target>.95 and model.sun_level>dark,"return to sun")
	w._sun_map=original

func walls(c,track):
	var pose=track.pose_at(20)
	var wall=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(12,4,.6)
	wall.add_child(shape)
	wall.collision_layer=2
	wall.collision_mask=0
	root.add_child(wall)
	wall.transform=pose.translated_local(Vector3(0,1,-4))
	var d=c.damage
	var impacts=[]
	d.impact.connect(func(kind,kmh,point): impacts.append([kind,kmh,point]))
	check(c.collision_mask==2,"solo mask")
	c.racing=true
	check(c.collision_mask==6,"race mask")
	c.controls_enabled=true
	for speed in [20,45,85,140]:
		impacts.clear()
		d.repair()
		check(c.model.glass.get_shader_parameter("dent_count")==0,"repair clears lamp dents")
		c.place(pose)
		c.linear_velocity=-pose.basis.z*(speed/3.6)
		for tick in 50:
			await physics_frame
			if not impacts.is_empty(): break
		var expected={20:d.LIGHT,45:d.MEDIUM,85:d.HEAVY,140:d.HEAVY}[speed]
		print(c.id," wall ",speed," ",impacts," health ",d.health)
		check(d.last_hit==expected and impacts.size()==1,str(c.id)+" wall "+str(speed))
		if speed==20: check(d.health>=92 and d.health<=98 and d.count==0,"light hit")
		if speed==45:
			check(d.health>=65 and d.health<=88 and d.count==1 and d.smoke>0 and c.power_scale<1.,"medium hit")
			check(absf(d.dents[0].z+c.half.y)<.65,"front dent in model space")
			check(c.model.glass.get_shader_parameter("dent_count")==1,"lamp dent enabled")
			for key in ["dents","pushes","sag","twist","crease","axle"]:
				check(c.model.glass.get_shader_parameter(key)==c.model.paint.get_shader_parameter(key),"lamp matches body "+key)
			c.place(pose)
			check(d.count==1 and c.power_scale<1.,"R keeps damage")
		if speed==85: check(not d.broken and d.health>25 and d.health<65,"heavy hit leaves a damaged car")
		if speed==140:
			check(d.broken,"wrecking hit")
			c.controls_enabled=false
			Engine.time_scale=Settings.CRASH_SLOW
			for tick in 90: await physics_frame
			Engine.time_scale=1.
			check(c.transform.is_finite() and c.speed_kmh()<140 and c.angular_velocity.is_finite(),"stable slow collision")
			c.controls_enabled=true
	# A vehicle-layer obstacle gives the same impulse with a reduced damage factor.
	wall.collision_layer=4
	d.repair()
	c.place(pose)
	c.linear_velocity=-pose.basis.z*(40./3.6)
	for tick in 32: await physics_frame
	check(d.last_hit==d.LIGHT,"vehicle contact factor")
	wall.free()
	d.repair()
	check(c.power_scale==1. and d.health==100. and d.count==0 and d.smoke==0.,"full repair")

func swipe(track):
	var r=load("res://race/race.tscn").instantiate()
	r.testing=true
	r.simulation=true
	root.add_child(r)
	r.rivals=4
	r.difficulty=2
	r.start()
	r.retry()
	r.tick(3.)
	var d=r.field.drivers[3]
	r.field.clock=Settings.RIVAL_DUEL_WAIT+1.
	d.aggression=1.
	r.car.command=Vector3(0,1,0)
	for c in [r.car,d.car]:
		var offset=1.2 if c==d.car else -1.2
		c.place(track.pose_at(40.,offset),40.)
		c.linear_velocity=track.dir_at(40.)*20.
		c.gear=3
	d.lane=1.2
	d.progress=40.
	r.progress=40.
	var pushed=0.
	var swiped=false
	for tick in 105:
		await physics_frame
		swiped=swiped or d.move==d.SWIPE
		pushed=maxf(pushed,-1.2-r.car.road_side)
	print("Swipe displacement ",pushed," hp ",r.damage.health," rival ",d.car.damage.health)
	check(swiped and d.rest>0. and not d.move,"swipe then release")
	check(pushed>.2 and r.damage.car_hits==1 and d.car.damage.car_hits==1,"door contact pushes and damages both cars")
	r.free()

func rear_contact(track):
	var cars=[]
	for i in 2:
		var c=load("res://vehicles/rally_car.tscn").instantiate()
		c.setup(&"jeep")
		c.racing=true
		root.add_child(c)
		c.controls_enabled=true
		c.place(track.pose_at(70.-i*7.),70.-i*7.)
		cars.append(c)
	# Even a large speed difference must leave both drivers in the race.
	cars[1].linear_velocity=track.dir_at(63.)*45.
	for tick in 20: await physics_frame
	for c in cars:
		check(c.damage.car_hits==1 and c.damage.health<100. and not c.damage.broken,"one car hit, no instant wreck")
		check(c.damage.count>0,"panel dent")
	check(cars[0].linear_velocity.length()>5.,"rear impact pushes the other car")
	for c in cars: c.free()

func jumps(c,track,marks):
	var landings=[]
	c.landed.connect(func(v): landings.append(v))
	for jump in marks:
		var crest=jump.s if jump is Dictionary else jump
		var takeoff=track.pose_at(crest-14.)
		landings.clear()
		c.place(takeoff)
		c.gear=4
		c.linear_velocity=-takeoff.basis.z*36.
		for tick in 74:
			await physics_frame
			if c.s>crest and c.on_ground and not landings.is_empty(): break
		check(c.s>crest and c.transform.is_finite(),str(c.id)+" runout "+str(crest))
		if landings.is_empty():
			# A crest can keep the tyres planted. Exercise an airborne launch there too.
			var lip=track.pose_at(crest)
			c.place(lip.translated(Vector3.UP*.65))
			c.linear_velocity=-lip.basis.z*Settings.DRIVE_JUMP
			for tick in 65:
				await physics_frame
				if not landings.is_empty(): break
		check(not landings.is_empty(),str(c.id)+" landing "+str(crest))
		check(c.damage.health==100. and c.damage.last_hit==c.damage.NONE,"jump damage "+str(crest))
		print(c.id," crest ",crest," landings ",landings)
	# Also force full droop on a slow car so even a short flight exercises landed.
	c.place(track.pose_at(marks[0].s if marks[0] is Dictionary else marks[0]).translated(Vector3.UP*1.5))
	landings.clear()
	for tick in 85: await physics_frame
	check(not landings.is_empty() and c.damage.health==100.,"drop and suspension")

func recovery(r,track):
	var dummy=r.car
	var c=load("res://vehicles/rally_car.tscn").instantiate()
	c.setup(&"jeep")
	r.add_child(c)
	r.car=c
	c.place(track.pose_at(10))
	c.controls_enabled=true
	c.throttle=1.
	r.tick(Settings.RECOVER_WAIT-.1)
	check(not r.route.stuck,"stuck too early")
	r.tick(.1)
	check(r.route.stuck,"stuck under throttle")
	c.place(track.pose_at(16))
	c.brake_amount=1.
	r.tick(.1)
	check(not r.route.stuck,"movement clears hint")
	r.tick(Settings.RECOVER_WAIT)
	check(r.route.stuck,"stuck under brake")
	c.brake_amount=0.
	r.tick(5.)
	check(not r.route.stuck,"intentional stop")
	c.wading=true
	r.tick(6.)
	check(r.route.river and r.hud.show_recover() and r.penalty==0,"stay in river")
	c.linear_velocity=Vector3.LEFT
	r.handle(KEY_R)
	check(c.linear_velocity.is_zero_approx() and c.rpm>0 and not c.wading and not r.route.river,"recovered at rest")
	r.car=dummy
	c.free()

func crash(r):
	r.damage.strike(130.,Vector3.FORWARD,Vector3.BACK)
	r.tick(1./60.)
	check(r.screen=="slow" and Engine.time_scale==Settings.CRASH_SLOW,"slow motion")
	check(not r.route.eligible,"wreck invalidates best")

func flow(track):
	var r=load("res://race/race.tscn").instantiate()
	r.testing=true
	r.parse_race("0,Medium,1")
	root.add_child(r)
	r.start()
	r.retry()
	r.tick(3.)
	recovery(r,track)
	r.retry()
	r.tick(3.)
	var d=r.damage
	d.repair(1.)
	d.strike(20.,Vector3.LEFT,Vector3.RIGHT)
	check(d.health==0. and d.broken and d.last_hit==d.LIGHT,"zero health")
	r.tick(.01)
	r.handle(KEY_ESCAPE)
	check(paused and Engine.time_scale==1.,"pause restores time")
	r.handle(KEY_ESCAPE)
	check(not paused and Engine.time_scale==Settings.CRASH_SLOW,"resume wreck")
	r.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(paused and Engine.time_scale==1.,"focus restores time")
	r.handle(KEY_ESCAPE)
	r.handle(KEY_BACKSPACE)
	check(r.screen=="count" and Engine.time_scale==1. and not d.broken,"restart restores time")
	r.tick(3.)
	crash(r)
	for i in 89: r.tick(Settings.CRASH_SLOW/60.)
	check(r.screen=="slow","real duration")
	r.tick(Settings.CRASH_SLOW/60.)
	check(r.screen=="wreck" and paused and Engine.time_scale==1. and r.hud.rows("wreck")==2,"wreck screen")
	r.handle(KEY_ENTER)
	check(r.screen=="count" and not paused and d.health==100.,"wreck restart")
	r.tick(3.)
	crash(r)
	r.handle(KEY_ESCAPE)
	r.handle(KEY_UP)
	r.handle(KEY_ENTER)
	check(r.screen=="menu" and not paused and Engine.time_scale==1.,"menu restores time")
	r.difficulty=0
	r.start()
	r.retry()
	r.tick(3.)
	var s=track.checkpoints[1]
	for where in [s-2,s+2,s+45]:
		r.car.transform=track.pose_at(where)
		r.tick(.1)
	r.damage.strike(40.,Vector3.RIGHT,Vector3.LEFT)
	var easy=r.damage.health
	crash(r)
	r.tick(Settings.CRASH_DURATION*Settings.CRASH_SLOW)
	check(r.hud.rows("wreck")==3,"Easy choice")
	var before=r.elapsed
	r.handle(KEY_ENTER)
	check(r.screen=="drive" and not paused and Engine.time_scale==1. and r.car.controls_enabled,"Easy resumes")
	check(r.damage.health==Settings.REPAIR_HEALTH and r.damage.count==0 and not r.damage.broken,"Easy repair")
	check(r.gate==2 and r.progress==s and r.car.position.distance_to(track.pos_at(s))<.1,"last checkpoint")
	check(r.elapsed==before+Settings.REPAIR_PENALTY and not r.route.eligible,"repair penalty and best")
	r.path="user://test_wreck.sar"
	for i in range(2,track.checkpoints.size()+1):
		var line=track.length if i==track.checkpoints.size() else track.checkpoints[i]
		for at in [line-2,line+2]:
			r.car.transform=track.pose_at(at)
			r.tick(.1)
	check(r.screen=="result" and not r.record and not FileAccess.file_exists(r.path),"no best ghost after wreck")
	r.difficulty=2
	r.retry()
	r.damage.strike(40.,Vector3.RIGHT,Vector3.LEFT)
	check(r.damage.health<easy,"difficulty")
	r.free()

func _run():
	await process_frame
	var track=root.get_node("Track")
	var marks=track.baked_jumps
	check(not marks.is_empty(),"jump markers")
	root.get_node("Weather").set_mode(&"clear")
	var scene=load("res://vehicles/rally_car.tscn")
	for spec in load("res://vehicles/rally_car.gd").list():
		var c=scene.instantiate()
		c.setup(spec.id)
		root.add_child(c)
		shade(c,track)
		await walls(c,track)
		if not marks.is_empty(): await jumps(c,track,marks)
		c.free()
	await rear_contact(track)
	await swipe(track)
	flow(track)
	print("Damage failures ",fails)
	quit(int(fails>0))
