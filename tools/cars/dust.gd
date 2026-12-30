extends SceneTree
## On Colab: /content/godot --path game --fixed-fps 30 --resolution 960x540
## -s /content/p/tools/cars/dust.gd -- folder [quick|sheet] [ghost]
## Physics runs once per frame. Render the television angles at the same instant.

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
var timings := PackedInt32Array()

func _initialize() -> void:
	run.call_deferred()

func snap(label: String) -> void:
	camera.force_update_transform()
	RenderingServer.force_draw(false,0.)
	var image := root.get_texture().get_image()
	image.save_jpg(folder+"/"+label+".jpg",.96)
	if not label.contains("seq"):
		print(label," f=",frame," kph=%.2f s=%.1f sand=%.2f slip=%.2f" % [car.speed_kmh(),car.s,car.sand,car.slip],
			" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" prim=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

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
			shoot(name)
			if name=="landing": print("Landed ",impacts)
		elif all_angles and i>=count-10:
			shoot(name,"%sseq%02d" % [name,i-count+10])
	Input.action_release("accelerate")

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
	folder="/content/"+args[0]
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
	camera=load("res://vehicles/car_camera.gd").new()
	car=load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	if car.get_child_count()<3:
		quit(1)
		return
	root.add_child(camera)
	camera.target=car
	camera.current=true
	camera.set_process(false)
	car.place(track.pose_at(55.))
	car.landed.connect(func(strength): impacts.append([frame,strength]))
	world.set_focus(car)
	for i in 12: await process_frame
	effects=car.get_child(2)
	effects.set_process(false)
	car.controls_enabled=true
	await drive("plain",55.,51 if quick else 150)
	await drive("slide",2060.,46)
	await drive("landing",145.,23)
	await drive("snow",55.,48)
	await drive("rain",55.,48)
	await drive("dunes",2060.,48)
	await drive("launch",85.,15)
	if "ghost" in args: await ghost_pass()
	timings.sort()
	print("Dust script us p50=",timings[timings.size()/2]," p95=",timings[int(timings.size()*.95)],
		" p99=",timings[int(timings.size()*.99)]," max=",timings[-1]," samples=",timings.size())
	world.set_focus(camera)
	camera.target=null
	car.free()
	# Force-drawing only the sampled views can leave audio playback and
	# tile updates outstanding. Allow normal frames to flush at teardown.
	RenderingServer.render_loop_enabled=true
	for i in 6: await process_frame
	quit()

