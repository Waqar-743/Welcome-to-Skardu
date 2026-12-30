extends SceneTree
## --fixed-fps 30 -s /content/p/tools/cars/water.gd -- /content/after [quick|replay|coverage]
## Force additional camera views without advancing the physics simulation.
const PUDDLE := 1155.5
const BANK := Vector3(3604,0,-2120)
const LAND := Vector3(-.866,0.,.5)
var world
var track
var weather
var car
var camera
var view
var splash
var out := "/content/review"
var quick := false
var failed := false
var code := ""
var costs: Array[int] = []
var coverage := false
var max_fill := 0.
var brightest := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size(): out = args[0]
	coverage = "coverage" in args
	quick = "quick" in args or coverage
	DirAccess.make_dir_recursive_absolute(out)
	world = root.get_node("World")
	track = root.get_node("Track")
	weather = root.get_node("Weather")
	world.apply_quality(1)
	weather.set_mode(&"rain")
	if DisplayServer.get_name()=="headless":
		var p: Vector3 = track.pose_at(PUDDLE,.78).origin
		var depth: float = load("res://vehicles/splash.gd").depth_at(p.x,p.z)
		print("Headless wheel sample ",depth)
		quit(int(depth<.12))
		return
	view = load("res://world/world_view.gd").new()
	root.add_child(view)
	root.add_child(load("res://world/sky.gd").new())
	root.add_child(load("res://world/weather_view.tscn").instantiate())
	camera = load("res://vehicles/car_camera.gd").new()
	root.add_child(camera)
	camera.current = true
	camera.set_process(false)
	car = load("res://vehicles/rally_car.tscn").instantiate()
	car.setup(&"jeep")
	root.add_child(car)
	world.set_focus(car)
	camera.target = car
	for node in car.get_children():
		if node.get_script() == load("res://vehicles/splash.gd"):
			splash = node
			node.set_process(false)
	if not splash:
		push_error("Car did not create its splash node")
		quit(1)
		return
	if coverage: setup_coverage()
	car.place(track.pose_at(PUDDLE-12.))
	camera._process(.033)
	RenderingServer.render_loop_enabled = false
	for i in 28:
		OS.delay_msec(5)
		await process_frame
		tick()
	if "replay" in args:
		await broadcast()
		await drain_audio()
		quit(int(failed))
		return
	if not quick:
		var p: Vector3 = track.pose_at(PUDDLE,.78).origin
		camera.fov = 52.
		camera.look_at_from_position(p+Vector3(.7,.73,1.35),p)
		snap("rain")
		if splash.has_method("depth_at"):
			await agreement()
		else:
			await process_frame
			RenderingServer.force_draw(false)
	for speed: int in [40,90]:
		code = str(speed)
		car.controls_enabled = true
		car.autopilot = true
		car.place(track.pose_at(PUDDLE-speed/3.6*.52))
		car.gear = 4 if speed==90 else 2
		car.linear_velocity = -car.basis.z*(speed/3.6+(.33 if speed==90 else -.36))
		camera.heading = Vector3.ZERO
		for i in 26:
			await process_frame
			tick()
			if i==16:
				if absf(car.speed_kmh()-speed)>.6: failed = true
				if splash.has_method("depth_at"):
					print("depth=",splash._previous," force=",splash._force," soak=",splash.soak)
				for angle in ["side","front","rear","track","wheel","drone","chase","bonnet"]:
					if quick and not angle in ["front","side","chase"]: continue
					shoot(angle,code+"_"+angle)
			if i>=11 and i<21 and speed==90: shoot("track","strip_%02d"%i)
			if i==22 and speed==90: shoot("drone","tracks")
	car.autopilot = false
	weather.set_mode(&"clear")
	for exit_run: bool in [false,true]:
		var heading := LAND.normalized()*(1. if exit_run else -1.)
		var start := BANK-heading*(5. if exit_run else 8.)
		start.y = maxf(world.height_at(start.x,start.z),world.water_y(start.x,start.z)-.75)
		car.place(Transform3D(Basis.looking_at(heading),start))
		car.gear = 3
		car.linear_velocity = heading*(15. if exit_run else 21.)
		Input.action_press("accelerate")
		camera.heading = Vector3.ZERO
		for i in 42:
			await process_frame
			tick()
			if i%4==0:
				print("bank ",exit_run," ",i," p=",car.position," offset=",snappedf((car.position-BANK).dot(LAND),.01)," wet=",car.wading," v=",snappedf(car.speed_kmh(),.1))
			if not exit_run and i in [12,21,32] or exit_run and i in [16,27,40]:
				code = ("exit" if exit_run else "entry")+str(i)
				for angle in ["side","chase"]:
					shoot(angle,code+"_"+angle)
			if not quick and not exit_run and i>=13 and i<23: shoot("chase","wake_%02d"%i)
			if not quick and not exit_run and i==32:
				shoot("inside","river_cabin")
				shoot("front","river_bow")
			if not quick and exit_run and i==40: shoot("wheel","drips")
		Input.action_release("accelerate")
		if not exit_run and not quick:
			weather.set_mode(&"rain")
			await process_frame
			tick()
			shoot("chase","river_rain")
			weather.set_mode(&"clear")
	if not costs.is_empty():
		costs.sort()
		print("splash us median=",costs[costs.size()>>1]," p95=",costs[int(costs.size()*.95)]," max=",costs[-1])
	if coverage:
		print("Chase peak screen equivalents=",max_fill," max channel=",brightest)
		if brightest>=255 or max_fill>1.5 or max_fill<=0.: failed = true
	camera.target = null
	world.set_focus(camera)
	car.free()
	await drain_audio()
	quit(int(failed))


func drain_audio() -> void:
	# The dummy mixer still needs wall time to release the car's WAV loops.
	for i in 8:
		OS.delay_msec(16)
		await process_frame


## Check the actual broadcast camera cuts and automatic splash updates on
## the interpolated 15 Hz replay, independently of the matched stills.
func broadcast() -> void:
	var lap = load("res://race/replay.gd").new()
	car.place(track.pose_at(PUDDLE-24.))
	car.autopilot = true
	car.controls_enabled = true
	car.gear = 4
	car.linear_velocity = -car.basis.z*25.5
	for i in 54:
		await process_frame
		lap.record(i/30.,car.s,car.ghost_state())
	camera.target = null
	car.hide()
	var show = load("res://race/broadcast.gd").new()
	root.add_child(show)
	show.choice = 3
	show.open(lap,&"jeep")
	show.eye.make_current()
	world.set_focus(show.car)
	var fx = show.car.get_child(-1)
	var peak := 0.
	for i in 43:
		await process_frame
		peak = maxf(peak,fx.soak)
		if i>=25 and i<35:
			show.eye.force_update_transform()
			snap("strip_%02d"%i,show)
		if i==35:
			show.choice = 5
			show.cut()
		if i==37:
			show.eye.force_update_transform()
			snap("rear",show)
	print("Replay peak soak=",peak)
	if peak<.5: failed = true
	world.set_focus(camera)
	show.free()
	car.free()


func tick() -> void:
	if not splash.has_method("depth_at"): return
	var start := Time.get_ticks_usec()
	splash._process(1./30.)
	costs.append(Time.get_ticks_usec()-start)
	if coverage: measure_coverage()


## Test only, at 384x216. Use the real vertices with no occluders or alpha
## cutouts. Add the same red value for each rasterised layer over black.
func setup_coverage() -> void:
	camera.cull_mask = 1<<4
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	for batch in splash.get_children():
		batch.layers = camera.cull_mask
		var mat: ShaderMaterial = batch.material_override
		var source := mat.shader.code.split("void fragment()")[0]
		var meter := Shader.new()
		meter.code = source.replace("blend_mix","blend_add, fog_disabled") + """
void fragment() { ALBEDO = vec3(1.); ALPHA = .04; }"""
		mat.shader = meter


func measure_coverage() -> void:
	camera.mode = 0
	camera._process(1./30.)
	camera.force_update_transform()
	RenderingServer.force_draw(false,1./30.)
	var pic := root.get_texture().get_image()
	var data := pic.get_data()
	var unit := 255
	var sum := 0
	var pixels := pic.get_width()*pic.get_height()
	for i in range(0,data.size(),roundi(float(data.size())/pixels)):
		if data[i]==0: continue
		unit = mini(unit,data[i])
		brightest = maxi(brightest,data[i])
		sum += data[i]
	max_fill = maxf(max_fill,float(sum)/(unit*pixels))
	if costs.size()%30==0:
		print("Coverage ",costs.size()," unit=",unit," peak=",max_fill," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func shoot(angle: String, label: String) -> void:
	if coverage: return
	var t: Transform3D = car.get_global_transform_interpolated()
	var p := t.origin
	var f := -t.basis.z
	f.y = 0.
	f = f.normalized()
	var r := f.cross(Vector3.UP)
	var eye := p
	var at := p+Vector3.UP*.12
	match angle:
		"bonnet","chase","inside":
			camera.mode = {"bonnet":3,"chase":0,"inside":2}[angle]
			camera._process(1./30.)
			snap(label)
			if angle=="inside":
				camera.mode = 0
				camera._process(1./30.)
			return
		"front":
			eye = p+f*6.3+r*1.1
			camera.fov = 40.
		"rear":
			eye = p-f*4.9+r*.7
			at = p+Vector3.UP*.2+f*2.
			camera.fov = 50.
		"side":
			eye = p+r*5.6+f*.74
			camera.fov = 44.
			if weather.wetness==0.: eye += r*2.3+Vector3.UP*1.3
		"track":
			eye = track.pose_at(PUDDLE+9.,9.).origin+Vector3.UP*1.25
			camera.fov = clampf(rad_to_deg(2.*atan(2.9/eye.distance_to(p))),13.,58.)
		"wheel":
			camera.fov = 52.
			eye = t*Vector3(car.model.width+1.05,-.22,-car.model.axle+1.5)
			at = t*Vector3(car.model.width,-.24,-car.model.axle-.25)
		"drone":
			camera.fov = 46.
			eye = p-f*14.7+r*5.3+Vector3.UP*8.4
			at = p+f*5.
	var min_y: float = maxf(world.height_at(eye.x,eye.z),world.water_y(eye.x,eye.z))
	eye.y = maxf(eye.y,min_y+{"front":.42,"rear":.72,"wheel":.16}.get(angle,.62))
	camera.look_at_from_position(eye,at)
	snap(label)


func snap(label: String, show = null) -> void:
	camera.force_update_transform()
	RenderingServer.force_draw(false,1./30.)
	var picture := root.get_texture().get_image()
	var result := picture.save_jpg(out.path_join(label+".jpg"),.97)
	if result!=OK: failed = true
	var progress: float = show.s if show else car.s
	var speed: float = show.car.speed_kmh() if show else car.speed_kmh()
	print(label," s=",snappedf(progress,.01)," kmh=",snappedf(speed,.1),
		" draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" save=",result)

## Feed the exact pool expression from the production shader to a GPU viewport.
## Both implementations sample the same track-space raster at 10 cm intervals.
func agreement() -> void:
	const W := 2000
	const H := 120
	var xy := Image.create(W,H,false,Image.FORMAT_RGF)
	var cpu := Image.create(W,H,false,Image.FORMAT_R8)
	for x in W:
		var t: Transform3D = track.pose_at(PUDDLE-100.+x*.1)
		for y in H:
			var p := t.origin+t.basis.x*(y*.1-6.)
			xy.set_pixel(x,y,Color(p.x,p.z,0.))
			cpu.set_pixel(x,y,Color(splash.depth_at(p.x,p.z),0.,0.))
	var shader := Shader.new()
	var ground: String = view._terrain_mat.shader.code
	var mask := ground.substr(ground.find("vec2 sample26 =")).split("vec3 eye =")[0]
	shader.code = """
shader_type canvas_item;
uniform sampler2D coord : filter_nearest;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D rally_surface : filter_linear, repeat_disable;
uniform sampler2D rally_mask : filter_linear, repeat_disable;
void fragment() {
	vec2 uv = texture(coord,UV).rg;
	vec2 ruv = ((uv-vec2(2816.,-5120.))*.5+.5)/1537.;
	vec2 normal = texture(rally_surface,ruv).rg*2.-1.;
	vec3 n = vec3(normal.x,sqrt(max(.02,1.-dot(normal,normal))),normal.y);
	float lateral = texture(rally_mask,ruv).r;
	float pool = 0.;
	float cl2 = 1.;
	""" + mask + """
	COLOR = vec4(pool,0.,0.,1.);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("coord",ImageTexture.create_from_image(xy))
	for param in ["detail_tex","rally_surface","rally_mask"]:
		mat.set_shader_parameter(param,view._terrain_mat.get_shader_parameter(param))
	var vp := SubViewport.new()
	vp.size = Vector2i(W,H)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.material = mat
	rect.size = Vector2(W,H)
	vp.add_child(rect)
	root.add_child(vp)
	await process_frame
	RenderingServer.force_draw(false)
	var gpu := vp.get_texture().get_image()
	var plot := Image.create(W,H*3,false,Image.FORMAT_RGB8)
	var miss := 0
	var wet := 0
	var err := 0.
	for y in H:
		for x in W:
			var a := gpu.get_pixel(x,y).r
			var b := cpu.get_pixel(x,y).r
			var differs := (a>.12)!=(b>.12)
			if differs: miss += 1
			if a>.12: wet += 1
			err += absf(a-b)
			plot.set_pixel(x,y,Color(.82,.72,.56).lerp(Color(.08,.3,.63),a))
			plot.set_pixel(x,y+H,Color(.82,.72,.56).lerp(Color(.08,.3,.63),b))
			plot.set_pixel(x,y+2*H,Color.RED if differs else Color(.04,.1,.17))
	print("200 m GPU wet=",wet," mismatches=",miss,"/",W*H," MAE=",err/(W*H))
	if miss>W*H*.02 or wet==0: failed = true
	plot.save_png(out.path_join("agreement.png"))
	vp.free()
