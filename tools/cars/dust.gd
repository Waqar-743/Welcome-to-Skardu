extends SceneTree
## On Colab: /content/godot --path game --fixed-fps 30 --resolution 960x540
## -s /content/p/tools/cars/dust.gd -- folder [quick|sheet|effects|wind] [ghost]
## Render the television angles at the same instant. Use effects for just the nine wheel shots.

var world
var track
var weather
var car
var camera
var folder: String
var quick: bool
var all_angles: bool
var stand: Vector3
var road: Basis
var impacts := []
var frame := 0
var effects
var weather_view
var splash
var failed := false
var timings := PackedInt32Array()

func _initialize() -> void:
	run.call_deferred()

func snap(label: String) -> void:
	camera.force_update_transform()
	weather_view._process(0.)
	RenderingServer.force_draw(false,0.)
	var image := root.get_texture().get_image()
	if image.save_jpg(folder+"/"+label+".jpg",.96)!=OK:
		failed=true
		push_error("Could not save "+label)
		return
	print("SHOT ",label)
	if not label.contains("seq"):
		print(label," f=",frame," kph=%.2f s=%.1f sand=%.2f slip=%.2f" % [car.speed_kmh(),car.s,car.sand,car.slip],
			" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" prim=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if label=="asphalt_drift":
		for child in effects.get_children():
			if child is MeshInstance3D: compare_pass(image,child,"rubber",-1.)
	if label=="blown_sand":
		compare_pass(image,weather_view.blown,"wind",1.)

# Capture-only A/B. The second draw changes just one batch and advances
# neither simulation nor shaders. Baked brake stains cancel out too.
func compare_pass(image: Image,batch: Node3D,label: String,sign_dir: float) -> void:
	var shown := batch.visible
	batch.hide()
	RenderingServer.force_draw(false,0.)
	var reference := root.get_texture().get_image()
	batch.visible=shown
	var changed := 0
	var peak := 0.
	for y in range(image.get_height()>>1,image.get_height(),4):
		for x in range(0,image.get_width(),4):
			var delta := sign_dir*(image.get_pixel(x,y).r-reference.get_pixel(x,y).r)
			if delta>.027: changed+=1
			peak=maxf(peak,delta)
	print("PASS CHECK ",label," samples changed=",changed," peak=",peak)
	if changed<12:
		push_error("Too few visible "+label+" samples in lower half")
		failed=true

func aim(at: Vector3,look: Vector3,fov: float,clearance := .42) -> void:
	at.y = maxf(at.y,world.height_at(at.x,at.z)+clearance)
	camera.fov = fov
	camera.look_at_from_position(at,look)

func shoot(label: String,filename := "") -> void:
	var t: Transform3D = car.get_global_transform_interpolated()
	var p := t.origin
	var h := -t.basis.z
	h.y=0.
	h=h.normalized()
	var r := h.cross(Vector3.UP)
	var age := frame/30.
	match label:
		"trackside": aim(stand,p+Vector3.UP*.15,clampf(rad_to_deg(2.*atan(2.9/stand.distance_to(p))),13.,58.))
		"front": aim(p+h*6.3+r*1.1,p+Vector3.UP*.12,40.)
		"side": aim(p+r*5.6+h*(.9-age*.3),p+Vector3.UP*.08,44.,.62)
		"wheel":
			camera.fov=52.
			camera.look_at_from_position(t*Vector3(car.model.width+1.05,-.22,-car.model.axle+1.5),t*Vector3(car.model.width,-.24,-car.model.axle-.25),t.basis.y)
		"rear": aim(p-h*4.9+r*.7,p+Vector3.UP*.2+h*2.,50.,.72)
		"drone": aim(p-h*(15.-age*.6)+r*(5.+age*.6)+Vector3.UP*8.4,p+h*5.,46.,3.)
		"chase","bonnet":
			camera.mode=3 if label=="bonnet" else 0
			camera.heading = -h
			camera._process(1./30.)
		"slide": aim(p+road*Vector3(-7.5,1.23,8.),p+road*Vector3(0,.55,2.6),39.)
		"ruts": aim(t*Vector3(1.23,.17,5.5),t*Vector3(.75,-.58,2.9),34.)
		"veil": aim(t*Vector3(18,17,38),t*Vector3(0,0,46),64.)
		_: aim(t*Vector3(10.4,.92,-4.9),t*Vector3(0,.54,5.),36.)
	snap(label if filename.is_empty() else filename)

func drive(name: String,start: float,count: int) -> void:
	weather.set_mode(name if name in ["rain","snow"] else "clear")
	var pose: Transform3D = track.pose_at(start)
	road=pose.basis
	stand=track.pose_at(start+57.,9.).origin+Vector3.UP*1.25
	if name=="landing": pose.origin.y+=1.5
	car.place(pose)
	car.autopilot=true
	if name!="launch":
		car.gear=4
		car.linear_velocity=-car.basis.z*(23.83 if name=="plain" else 23.)
	impacts.clear()
	for i in count:
		frame=i
		if name=="slide" and i==16:
			car.autopilot=false
			Input.action_press("handbrake")
			Input.action_press("steer_right")
		if name=="slide" and i==37:
			Input.action_release("handbrake")
			Input.action_release("steer_right")
			Input.action_press("accelerate")
		await process_frame
		var since := Time.get_ticks_usec()
		effects._process(1./30.)
		timings.append(Time.get_ticks_usec()-since)
		if timings[-1]>400: print("Dust over 400 us ",name," frame ",i," us ",timings[-1])
		# Flush interpolation and shadow updates before each sequence.
		if i==(40 if name=="plain" else count-11):
			camera.global_transform=car.get_global_transform_interpolated().translated_local(Vector3(0,2.,5.))
			camera.force_update_transform()
			RenderingServer.force_draw(false,0.)
		if name=="plain":
			if i in range(41,51):
				shoot("wide","seq%02d" % (i-41))
				if all_angles:
					for view in ["side","trackside","rear","drone","chase","front","bonnet","wheel"]:
						shoot(view,"%sseq%02d" % [view,i-41])
			if i==46:
				for view in ["side","trackside","rear","drone","chase","front","bonnet","wheel","wide","ruts"]: shoot(view)
			if i==149: shoot("veil")
		elif i==count-1:
			shoot(name,"landing_plain" if name=="landing" else name)
			if name=="landing": print("Landed ",impacts)
		elif all_angles and i>=count-10:
			shoot(name,"%sseq%02d" % [name,i-count+10])
	Input.action_release("accelerate")

# Keep the real suspension, surfaces and water queries active. The spin
# imposes a yaw rate so different handling tunes still complete a full turn.
func sample(label: String,start: float,offset: float,mode: StringName) -> void:
	weather.set_mode(mode)
	var pose: Transform3D = track.pose_at(start,offset)
	road=pose.basis
	var heading := -road.z
	var drift := label in ["sand_brake_turn","snow_drift","asphalt_drift","mud_rain"]
	var spin := label=="sand_360"
	var speed := 60./3.6 if label=="sand_60" else 22.
	if spin: speed=13.
	if label=="landing":
		pose.origin.y+=1.15
		speed=10.5
	if label=="blown_sand":
		speed=0.
		weather_view.wind_time=maxf(0.,PI*.5/maxf(.001,Settings.BLOWN_GUST)-1.)
	car.autopilot=false
	car.place(pose)
	car.gear=3
	car.linear_velocity=heading*speed
	impacts.clear()
	var yaw := 0.
	var strongest := 0.
	var captured := false
	if label=="blown_sand":
		# Look into the sun, across the wind, with both raised shoulders in frame.
		var eye: Vector3=track.pose_at(start-12.,2.).origin
		aim(eye+Vector3.UP*1.05,track.pose_at(start-28.).origin,57.)
	else:
		aim(pose.origin+road*Vector3(6.,2.,7.),pose.origin,48.)
	for i in 95:
		frame=i
		if drift and i==9:
			Input.action_press("handbrake")
			Input.action_press("steer_right")
		if spin:
			car.angular_velocity=-road.y*4.1
		if label=="sand_60":
			car.linear_velocity=heading*speed
		await process_frame
		var since := Time.get_ticks_usec()
		var dt := root.get_process_delta_time()
		effects._process(dt)
		timings.append(Time.get_ticks_usec()-since)
		splash._process(dt)
		var t: Transform3D = car.get_global_transform_interpolated()
		var p := t.origin
		var forward := (-t.basis.z).slide(road.y).normalized()
		yaw-=heading.signed_angle_to(forward,road.y)
		heading=forward
		if i==5: RenderingServer.force_draw(false,0.)
		if spin and yaw>=TAU:
			print("Spin degrees ",rad_to_deg(yaw))
			aim(p+road*Vector3(6.,6.,8.),p+road.z*3.,51.)
		elif drift and i>=29 and ((car.slip>.44 and absf(yaw)>.28) or i>=39):
			if label=="asphalt_drift":
				aim(p+road*Vector3(-5.4,3.2,8.4),p+road.z*2.9,45.)
			else:
				aim(p+road*Vector3(-6.,2.25,6.5),p+road.z*1.9,44.)
		elif label=="sand_60" and i==40:
			aim(p+road*Vector3(6.7,.93,-2.1),p+road.z*1.5,40.)
		elif label=="landing" and impacts:
			var ticks := Engine.get_physics_frames()-int(impacts[0][2])
			if ticks<roundi(.12*Engine.physics_ticks_per_second): continue
			if not car.on_ground or effects.down!=15: continue
			print("Landed ",impacts," seconds since contact=",float(ticks)/Engine.physics_ticks_per_second," down=",effects.down)
			aim(p+road*Vector3(6.6,2.45,3.6),p+road.z*1.1,44.)
		elif label=="puddle":
			var force := 0.
			for k in 4: force=maxf(force,splash._force[k])
			strongest=maxf(strongest,force)
			if i<14 or (force<.75 and (force<=0. or force>=strongest)):
				if i<34: continue
				break
			print("Water depth ",splash._previous," force ",splash._force)
			aim(p+road*Vector3(4.8,.7,-5.),p,39.)
		elif label=="blown_sand" and weather_view.wind_time*Settings.BLOWN_GUST>=PI*.5:
			print("Gust ",sin(weather_view.wind_time*Settings.BLOWN_GUST)," visible=",weather_view.blown.is_visible_in_tree())
		else:
			continue
		print(label," surface ",effects.surfaces," slip ",effects.slides," load ",effects.loads)
		snap(label)
		captured=true
		break
	Input.action_release("handbrake")
	Input.action_release("steer_right")
	if not captured:
		push_error("Missed "+label+" yaw="+str(rad_to_deg(yaw))+" peak splash="+str(strongest))
		failed=true

func wheel_shots() -> void:
	splash.set_process(false)
	await sample("sand_60",2272.,-17.,&"clear")
	await sample("sand_brake_turn",2184.,24.,&"clear")
	await sample("sand_360",2272.,-17.,&"clear")
	await sample("asphalt_drift",45.,0.,&"clear")
	await sample("snow_drift",2184.,24.,&"snow")
	await sample("mud_rain",2272.,-17.,&"rain")
	await sample("puddle",1155.5-11.,0.,&"rain")
	await sample("landing",55.,17.,&"clear")
	await sample("blown_sand",2462.,0.,&"clear")
	splash.set_process(true)

# Follow a gust from all three driving views with the real camera and moving car.
func wind_views(start: float,label: String) -> void:
	car.place(track.pose_at(start))
	car.autopilot=true
	car.gear=4
	car.linear_velocity=-car.basis.z*21.5
	camera.heading=Vector3.ZERO
	weather_view.wind_time=maxf(0.,PI*.5/maxf(.001,Settings.BLOWN_GUST)-1.)
	for i in 37:
		frame=i
		await process_frame
		var dt := root.get_process_delta_time()
		var since := Time.get_ticks_usec()
		effects._process(dt)
		timings.append(Time.get_ticks_usec()-since)
		camera._process(dt)
		if i==5: RenderingServer.force_draw(false,0.)
		if i!=23 and i!=35: continue
		for mode: int in 3:
			camera.mode=mode
			camera._process(0.)
			snap("wind_%s_%s_%02d" % [label,["chase","far","cockpit"][mode],i])
		camera.mode=0
		camera._process(0.)
	car.autopilot=false

func ghost_pass() -> void:
	var ghost=load("res://vehicles/ghost_car.tscn").instantiate()
	ghost.setup(&"jeep")
	root.add_child(ghost)
	for i in 52:
		frame=i
		var state: PackedFloat32Array=car.ghost_state()
		var p: Vector3=car.global_position-car.basis.x*2.9-car.basis.z*6.5
		state[0]=p.x
		state[1]=world.height_at(p.x,p.z)+.64
		state[2]=p.z
		ghost.show_state(state)
		await process_frame
		effects._process(1./30.)
		if i>=42: shoot("chase","ghost%02d" % (i-42))
	print("Ghost quads ",ghost.get_child(1).clouds.instance_count," player ",effects.clouds.instance_count)
	ghost.free()

func run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not root.has_node("World"):
		push_error("Run with --path game and pass a capture folder after --")
		quit(1)
		return
	folder=args[0] if args[0].is_absolute_path() else "/content/"+args[0]
	quick="quick" in args
	all_angles=not quick and not "sheet" in args
	DirAccess.make_dir_recursive_absolute(folder)
	world=root.get_node("World")
	track=root.get_node("Track")
	weather=root.get_node("Weather")
	world.apply_quality(1)
	RenderingServer.render_loop_enabled=false
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	weather_view=load("res://world/weather_view.tscn").instantiate()
	root.add_child(weather_view)
	camera=load("res://vehicles/car_camera.gd").new()
	car=load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	for child in car.get_children():
		if child.get_script()==load("res://vehicles/effects.gd"): effects=child
		if child.get_script()==load("res://vehicles/splash.gd"): splash=child
	if not effects or not splash or DisplayServer.get_name()=="headless":
		push_error("Need a rendered car with wheel effects and splash")
		quit(1)
		return
	root.add_child(camera)
	camera.target=car
	camera.current=true
	camera.set_process(false)
	car.place(track.pose_at(55.))
	car.landed.connect(func(strength): impacts.append([frame,strength,Engine.get_physics_frames()]))
	world.set_focus(car)
	for i in 12: await process_frame
	effects.set_process(false)
	car.controls_enabled=true
	if "wind" in args:
		splash.set_process(false)
		await sample("blown_sand",2462.,0.,&"clear")
		splash.set_process(true)
		await wind_views(155.,"start")
		await wind_views(2440.,"dunes")
	else:
		await wheel_shots()
	if not "effects" in args and not "wind" in args:
		await drive("plain",55.,51 if quick else 150)
		await drive("slide",2060.,46)
		await drive("landing",145.,23)
		await drive("snow",55.,48)
		await drive("rain",55.,48)
		await drive("dunes",2060.,48)
		await drive("launch",85.,15)
	if "ghost" in args: await ghost_pass()
	timings.sort()
	print("Dust script us p50=",timings[timings.size()>>1]," p95=",timings[int(timings.size()*.95)],
		" p99=",timings[int(timings.size()*.99)]," max=",timings[-1]," samples=",timings.size())
	world.set_focus(camera)
	camera.target=null
	car.free()
	# Force-drawing only the sampled views can leave audio playback and
	# tile updates outstanding. Allow normal frames to flush at teardown.
	RenderingServer.render_loop_enabled=true
	for i in 6: await process_frame
	quit(int(failed))
